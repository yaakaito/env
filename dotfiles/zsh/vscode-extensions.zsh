if [ ! -f ~/.zsh/.vscode-extensions ]; then
  echo "VSCode拡張機能のインストールを開始します..."
  code --install-extension github.copilot-chat
  touch ~/.zsh/.vscode-extensions
fi
