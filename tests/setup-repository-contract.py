import http.server
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import threading
import unittest


REPO_ROOT = Path(__file__).resolve().parents[1]
ROOT_FILES = (
    "README.md", "CLAUDE.md", ".editorconfig", ".gitignore",
    ".env.example", "package.json", "bunfig.toml",
)


class SetupRepositoryContract(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="setup-repository-contract.")
        self.addCleanup(self.temp.cleanup)
        self.fixture = Path(self.temp.name)
        self.target = self.fixture / "project with spaces"
        self.target.mkdir()
        self.bin = self.fixture / "bin"
        self.bin.mkdir()
        self.write_command("npx", "exit 0\n")
        self.write_command("curl", '''args=()
for arg in "$@"; do
  case "$arg" in
    https://raw.githubusercontent.com/*)
      args+=("$TEST_HTTP_URL/${arg#https://raw.githubusercontent.com/}") ;;
    *) args+=("$arg") ;;
  esac
done
exec "$REAL_CURL" "${args[@]}"
''')
        self.env = dict(os.environ, PATH=f"{self.bin}{os.pathsep}{os.environ['PATH']}",
                        REAL_CURL=shutil.which("curl"))
        self.mode = "success"
        self.fail_file = "package.json"
        self.requests = []
        self.started = threading.Event()
        self.release = threading.Event()
        self.race_file = None
        resources = {
            f"/yaakaito/env/main/repository-template/{filename}":
                REPO_ROOT / "repository-template" / filename
            for filename in ROOT_FILES
        }
        contract = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                source = resources.get(self.path)
                if source is None:
                    self.send_error(404)
                    return
                filename = source.name
                contract.requests.append(filename)
                data = source.read_bytes()
                if filename == contract.fail_file and contract.mode == "http-error":
                    self.send_error(503)
                    return
                if filename == contract.race_file:
                    (contract.target / filename).write_bytes(b"created during download\n")
                self.send_response(200)
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                if filename == contract.fail_file and contract.mode in ("disconnect", "wait"):
                    self.wfile.write(data[:max(1, len(data) // 2)])
                    self.wfile.flush()
                    contract.started.set()
                    if contract.mode == "wait":
                        contract.release.wait(timeout=15)
                    self.close_connection = True
                else:
                    self.wfile.write(data)

            def log_message(self, *_):
                pass

        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.server_thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.server_thread.start()
        self.addCleanup(self.stop_server)
        self.env["TEST_HTTP_URL"] = f"http://127.0.0.1:{self.server.server_port}"

    def stop_server(self):
        self.release.set()
        self.server.shutdown()
        self.server.server_close()
        self.server_thread.join()

    def write_command(self, name, body):
        command = self.bin / name
        command.write_text("#!/bin/bash\nset -euo pipefail\n" + body)
        command.chmod(0o755)

    def run_setup(self, mask=0o022, template="bun"):
        return subprocess.run(
            ["bash", "-c", 'umask "$1"; exec bash "$2" "$3" "$4"', "bash",
             f"{mask:03o}", str(REPO_ROOT / "bin/setup-repository"), template, str(self.target)],
            env=self.env, capture_output=True, text=True, timeout=15,
        )

    def assert_success(self, result):
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("Done!", result.stdout)

    def assert_failure(self, result, error):
        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertNotIn("Done!", result.stdout)
        self.assertIn(self.fail_file, result.stderr)
        self.assertIn(error, result.stderr)
        self.assertFalse((self.target / self.fail_file).exists())

    def assert_distribution(self, preserved=()):
        for filename in ROOT_FILES:
            if filename not in preserved:
                self.assertEqual((self.target / filename).read_bytes(),
                                 (REPO_ROOT / "repository-template" / filename).read_bytes())

    def assert_no_temporary_files(self, directories=()):
        self.assertEqual(sorted(path.name for path in self.target.iterdir()),
                         sorted((*ROOT_FILES, *directories)))

    def preserve_user_files(self):
        (self.target / "README.md").write_bytes(b"user README\n")
        self.link_target = self.fixture / "user CLAUDE.md"
        self.link_target.write_bytes(b"user instructions\n")
        (self.target / "CLAUDE.md").symlink_to(self.link_target)

    def assert_user_files(self):
        self.assertEqual((self.target / "README.md").read_bytes(), b"user README\n")
        self.assertTrue((self.target / "CLAUDE.md").is_symlink())
        self.assertEqual(self.link_target.read_bytes(), b"user instructions\n")
        self.assertNotIn("README.md", self.requests)
        self.assertNotIn("CLAUDE.md", self.requests)

    def test_http_failure_and_retry(self):
        """HTTP エラーと途中切断で不完全なファイルを残さず、再実行で取得を完了する。"""
        self.preserve_user_files()
        for mode, error in (("http-error", "503"), ("disconnect", "curl: (18)")):
            with self.subTest(mode=mode):
                self.mode = mode
                self.assert_failure(self.run_setup(), error)
                self.assert_user_files()
                self.assertEqual(sorted(path.name for path in self.target.iterdir()),
                                 sorted(ROOT_FILES[:5]))
        acquired = self.target / ".editorconfig"
        acquired.chmod(0o600)
        self.requests.clear()
        self.mode = "success"
        self.assert_success(self.run_setup())
        self.assertEqual(self.requests, ["package.json", "bunfig.toml"])
        self.assertEqual(acquired.stat().st_mode & 0o777, 0o600)
        self.assert_user_files()
        self.assert_distribution(preserved=("README.md", "CLAUDE.md"))
        self.assert_no_temporary_files()

    def test_success_preserves_existing_files_and_permissions(self):
        """公開テンプレートの内容と配置先、umask、既存ファイルとリンクの保持を検証する。"""
        self.env["TEST_REPO_ROOT"] = str(REPO_ROOT)
        self.write_command("npx", '''mkdir -p "$3"
cp -R "$TEST_REPO_ROOT/${2#yaakaito/env/}/." "$3/"
''')
        for template in ("deno", "node-pnpm", "bun"):
            with self.subTest(template=template):
                self.target = self.fixture / f"{template} project with spaces"
                self.target.mkdir()
                self.preserve_user_files()
                self.requests.clear()
                self.assert_success(self.run_setup(mask=0o027, template=template))
                self.assert_distribution(preserved=("README.md", "CLAUDE.md"))
                self.assert_user_files()
                trees = {
                    ".devcontainer": REPO_ROOT / "devcontainers" / template,
                    ".github": REPO_ROOT / "repository-template/.github",
                    ".vscode": REPO_ROOT / "repository-template/.vscode",
                }
                for directory, source in trees.items():
                    destination = self.target / directory
                    expected_files = sorted(path.relative_to(source) for path in source.rglob("*")
                                            if path.is_file())
                    self.assertEqual(sorted(path.relative_to(destination)
                                            for path in destination.rglob("*") if path.is_file()),
                                     expected_files, directory)
                    for filename in expected_files:
                        self.assertEqual((destination / filename).read_bytes(),
                                         (source / filename).read_bytes(), f"{directory}/{filename}")
                for filename in ROOT_FILES[2:]:
                    self.assertEqual((self.target / filename).stat().st_mode & 0o777, 0o640)
                self.assert_no_temporary_files(directories=trees)

    def test_vscode_download_failure(self):
        """VS Code 設定を取得できない場合は非0で終了する。"""
        self.env["TEST_REPO_ROOT"] = str(REPO_ROOT)
        self.write_command("npx", '''if [[ "$2" == "yaakaito/env/repository-template/.vscode" ]]; then
  exit 42
fi
mkdir -p "$3"
cp -R "$TEST_REPO_ROOT/${2#yaakaito/env/}/." "$3/"
''')
        result = self.run_setup()
        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_unknown_template_does_not_create_target(self):
        """未登録のテンプレート名では失敗し、新規ディレクトリを作成しない。"""
        self.target = self.fixture / "unknown project"
        result = self.run_setup(template="unknown")
        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertFalse(self.target.exists())

    def test_file_created_during_download_is_preserved(self):
        """取得中に作成されたファイルを確定時に上書きしない。"""
        self.race_file = ".gitignore"
        self.assert_success(self.run_setup())
        self.assertEqual((self.target / self.race_file).read_bytes(), b"created during download\n")
        self.assert_distribution(preserved=(self.race_file,))
        self.assert_no_temporary_files()

    def test_local_operation_failures_and_retry(self):
        """一時配置の作成と移動に失敗した場合も対象名とエラーを示し、再実行できる。"""
        self.fail_file = "README.md"
        for command in ("mktemp", "mv"):
            with self.subTest(command=command):
                self.write_command(command, f'echo "{command}: injected failure" >&2\nexit 1\n')
                self.assert_failure(self.run_setup(), f"{command}: injected failure")
                self.assertEqual(list(self.target.iterdir()), [])
                (self.bin / command).unlink()
        self.assert_success(self.run_setup())
        self.assert_distribution()
        self.assert_no_temporary_files()

    def test_interruption_and_retry(self):
        """中断で最終ファイルを作らず、強制終了の一時配置が残っても再実行できる。"""
        self.mode = "wait"
        for sig in (signal.SIGHUP, signal.SIGINT, signal.SIGTERM, signal.SIGKILL):
            with self.subTest(signal=sig):
                self.started.clear()
                process = subprocess.Popen(
                    ["bash", str(REPO_ROOT / "bin/setup-repository"), "bun", str(self.target)],
                    env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                    text=True, start_new_session=True,
                )
                try:
                    self.assertTrue(self.started.wait(timeout=10), "転送が開始されませんでした")
                    os.killpg(process.pid, sig)
                    stdout, stderr = process.communicate(timeout=10)
                finally:
                    if process.poll() is None:
                        os.killpg(process.pid, signal.SIGKILL)
                        process.communicate()
                self.assertNotEqual(process.returncode, 0, stdout + stderr)
                self.assertNotIn("Done!", stdout)
                self.assertFalse((self.target / self.fail_file).exists())
                if sig != signal.SIGKILL:
                    self.assertEqual(sorted(path.name for path in self.target.iterdir()),
                                     sorted(ROOT_FILES[:5]))
        self.mode = "success"
        self.release.set()
        self.assert_success(self.run_setup())
        self.assert_distribution()


if __name__ == "__main__":
    unittest.main(verbosity=2)
