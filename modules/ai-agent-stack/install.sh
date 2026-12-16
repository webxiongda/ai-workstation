#!/usr/bin/env bash
# 从仓库安装：gh repo clone（私有仓库）或 git clone（公开仓库）。
# 支持 curl 一行命令：
#   curl -fsSL https://raw.githubusercontent.com/webxiongda/ai-agent-stack/main/install.sh | bash
#
# 注意：私有仓库需要先 gh auth login；公开仓库可直接 git clone。

set -euo pipefail

REPO_SLUG="${AI_STACK_REPO:-webxiongda/ai-agent-stack}"
DEST="${AI_STACK_DIR:-$HOME/.ai-agent-stack/src}"

# 如果当前就是仓库目录（本地执行），直接转给 bootstrap.sh
if [ -f "$(dirname "$0")/bootstrap.sh" ]; then
  exec "$(dirname "$0")/bootstrap.sh" "$@"
fi

if ! command -v git >/dev/null 2>&1; then
  echo "缺少 git，请先安装 Xcode Command Line Tools：xcode-select --install" >&2
  exit 1
fi

if [ -d "$DEST/.git" ]; then
  echo "==> 更新已有仓库：$DEST"
  git -C "$DEST" pull --ff-only
else
  echo "==> 克隆 $REPO_SLUG 到 $DEST"
  mkdir -p "$(dirname "$DEST")"
  if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
    gh repo clone "$REPO_SLUG" "$DEST"
  else
    git clone "https://github.com/$REPO_SLUG.git" "$DEST"
  fi
fi

exec "$DEST/bootstrap.sh" "$@"
