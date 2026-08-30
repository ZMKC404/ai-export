#!/bin/bash
# ai-export 一键入口：下载/更新工具并启动
# 用法: curl -fsSL https://raw.githubusercontent.com/ZMKC404/ai-export/main/install.sh | bash
set -euo pipefail
DIR="$HOME/.ai-export"
if ! command -v git >/dev/null 2>&1; then
  echo "缺 git，先运行: xcode-select --install，装好后重试"; exit 1
fi
if [ -d "$DIR/.git" ]; then
  git -C "$DIR" pull -q 2>/dev/null || true
else
  git clone -q https://github.com/ZMKC404/ai-export.git "$DIR"
fi
bash "$DIR/ai-export.sh" "$@"
