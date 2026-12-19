if [ ! -f ~/.zsh/.vscode-extensions ] && command -v code >/dev/null 2>&1; then
  echo "VSCode拡張機能のインストールを開始します..."
  # code --install-extension github.copilot
  if code --install-extension github.copilot-chat; then
    touch ~/.zsh/.vscode-extensions
  fi
  # code --install-extension mhutchie.git-graph
  # code --install-extension eamodio.gitlens
  # code --install-extension quick-lint.quick-lint-js
  # code --install-extension RooVeterinaryInc.roo-cline
fi
