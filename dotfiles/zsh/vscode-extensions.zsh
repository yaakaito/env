if [ ! -f ~/.zsh/.vscode-extensions ] && command -v code >/dev/null 2>&1; then
  echo "VSCode拡張機能のインストールを開始します..."
  if code --install-extension github.copilot-chat; then
    touch ~/.zsh/.vscode-extensions
  fi
fi
