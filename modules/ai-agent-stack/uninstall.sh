#!/usr/bin/env bash
# 卸载 AI Agent Stack 写入的配置。
# 默认只移动配置到备份目录，不删除 Homebrew 包、不删除个人文件。
#
# 用法：./uninstall.sh [--yes] [--purge]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

PURGE=0
for arg in "$@"; do
  case "$arg" in
    --yes|-y) ASSUME_YES=1 ;;
    --purge) PURGE=1 ;;
    -h|--help)
      echo "用法: ./uninstall.sh [--yes] [--purge]"
      echo "  --yes    不询问"
      echo "  --purge  同时卸载由本仓库安装的 CLI（lark-cli / chrome-devtools-mcp / uv 工具）"
      exit 0 ;;
    *) die "未知参数: $arg" ;;
  esac
done

confirm "将把 ~/.config/opencode 等配置移动到备份目录，继续？" || {
  warn "已取消"
  exit 0
}

step "备份并移除配置"
if [ -e "$TARGET_HOME/.config/opencode" ]; then
  backup_path "$TARGET_HOME/.config/opencode" ".config/opencode"
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] rm -rf $TARGET_HOME/.config/opencode"
  else
    rm -rf "$TARGET_HOME/.config/opencode"
    ok "已移除 ~/.config/opencode"
  fi
else
  warn "$HOME/.config/opencode 不存在，跳过"
fi

step "移除跨 Agent 软链"
for link in \
  "$TARGET_HOME/.agents/AGENTS.md" \
  "$TARGET_HOME/.agents/skills" \
  "$TARGET_HOME/.claude/CLAUDE.md" \
  "$TARGET_HOME/.claude/skills" \
  "$TARGET_HOME/.codex/AGENTS.md" \
  "$TARGET_HOME/.codex/skills" \
  "$TARGET_HOME/.gemini/GEMINI.md" \
  "$TARGET_HOME/.gemini/skills" \
  "$TARGET_HOME/.grok/AGENTS.md" \
  "$TARGET_HOME/.grok/skills" \
  "$TARGET_HOME/.commandcode/AGENTS.md" \
  "$TARGET_HOME/.commandcode/skills" \
  "$TARGET_HOME/.kiro/steering/AGENTS.md" \
  "$TARGET_HOME/.kiro/skills" \
  "$TARGET_HOME/.copilot/copilot-instructions.md"; do
  [ -L "$link" ] || continue
  case "$(readlink "$link")" in
    "$TARGET_HOME/.config/opencode/"*)
      if [ "$DRY_RUN" = "1" ]; then
        dim "[dry-run] rm $link"
      else
        rm -f "$link"
        ok "已移除软链 $link"
      fi
      ;;
    *) dim "跳过非本仓库软链：$link" ;;
  esac
done

step "移除 shell 集成块"
ZSHRC="$TARGET_HOME/.zshrc"
if [ -f "$ZSHRC" ] && grep -qF '# >>> ai-agent-stack >>>' "$ZSHRC"; then
  backup_path "$ZSHRC" ".zshrc"
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] 从 $ZSHRC 删除 ai-agent-stack 块"
  else
    awk '
      $0 == "# >>> ai-agent-stack >>>" { skip = 1; next }
      $0 == "# <<< ai-agent-stack <<<" { skip = 0; next }
      !skip { print }
    ' "$ZSHRC" > "$ZSHRC.tmp"
    mv "$ZSHRC.tmp" "$ZSHRC"
    ok "已从 .zshrc 删除集成块"
  fi
else
  dim ".zshrc 没有 ai-agent-stack 块"
fi

if [ -e "$TARGET_HOME/.config/ai-agent-stack" ]; then
  backup_path "$TARGET_HOME/.config/ai-agent-stack" ".config/ai-agent-stack"
  [ "$DRY_RUN" = "1" ] || rm -rf "$TARGET_HOME/.config/ai-agent-stack"
  ok "已移除 shell 片段"
fi

if [ "$PURGE" = "1" ]; then
  step "卸载可选 CLI（--purge）"
  if have npm; then
    run npm uninstall -g @larksuite/cli chrome-devtools-mcp || warn "npm 卸载失败"
  fi
  if have uv; then
    run uv tool uninstall mcp-server-fetch || true
    run uv tool uninstall mcp-server-git || true
  fi
  warn "Homebrew 包与 GUI 应用未自动删除；需要时手动执行 brew uninstall / 拖到废纸篓。"
fi

printf '\n%s\n' "${GREEN}卸载完成。${NC}"
echo "备份保留在：$BACKUP_DIR"
echo "如需恢复：把备份里的文件复制回原路径即可。"
