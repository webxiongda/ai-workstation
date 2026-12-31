#!/usr/bin/env bash
# 以 OpenCode V2 为唯一标准源：V1 已全部移除；本机只保留 OpenCode 与 kiro-cli，Kiro 通过软链共享同一份规则与 Skills。
# 需要时手动跑一次：~/.agents/bin/magpie-share-all.sh
set -euo pipefail

M=/Applications/magpie.app/Contents/MacOS/magpie
# OpenCode 是规则与 Skills 的唯一真实源（canonical source）
SRC="$HOME/.config/opencode/AGENTS.md"
SKILL_SRC="$HOME/.config/opencode/skills"
LIB="$HOME/.config/magpie/library/skills"

# Skills 只喂给 opencode；MCP 保持分发给保留的 opencode / kiro-cli。
SKILL_AGENTS="opencode"
MCP_AGENTS="opencode,kiro-cli"
echo "skills → $SKILL_AGENTS（Kiro 走软链）"
echo "mcp    → $MCP_AGENTS"

# 规则不由 Magpie 写入（避免旧副本覆盖 Lessons），只同步 App 内镜像
"$M" library instructions agents none >/dev/null
"$M" library instructions set "$SRC" >/dev/null

# 保证真实源存在
[ -f "$SRC" ] || { echo "缺少规则源 $SRC" >&2; exit 1; }
mkdir -p "$SKILL_SRC"

# skills：库里已启用（有 Agent）且文件夹存在的，全部只发给 opencode
"$M" library 2>/dev/null | grep -E '^  [a-z0-9-]+ → ' | grep -v 'no agent' | awk '{print $1}' | while read -r s; do
  [ -d "$LIB/$s" ] || { echo "跳过 $s（文件夹不存在）"; continue; }
  "$M" library skill agents "$s" "$SKILL_AGENTS" >/dev/null && echo "skill $s ✓"
done

# MCP：全部发给保留的 Agent
"$M" library 2>/dev/null | awk '/^MCP servers/{f=1;next} /^Skills/{f=0} f && /^  [a-z0-9-]+ / && /→/{print $1}' | while read -r m; do
  "$M" library mcp agents "$m" "$MCP_AGENTS" >/dev/null && echo "mcp $m ✓"
done
"$M" library skill where shared >/dev/null

# 规则文件软链：全部指向 OpenCode 的唯一源（已是软链跳过；普通文件先备份再替换）
for f in "$HOME/.agents/AGENTS.md" "$HOME/.config/opencode/AGENTS.md" "$HOME/.kiro/steering/AGENTS.md"; do
  [ -d "$(dirname "$f")" ] || continue
  [ "$f" = "$SRC" ] && continue
  [ "$(readlink "$f" 2>/dev/null)" = "$SRC" ] && continue
  [ -e "$f" ] && mv "$f" "$f.bak-$(date +%Y%m%d-%H%M%S)"
  ln -s "$SRC" "$f" && echo "link $f ✓"
done

# Skills 目录软链：全部指向 OpenCode 的唯一 Skills 源
for d in "$HOME/.agents/skills" "$HOME/.kiro/skills"; do
  [ -d "$(dirname "$d")" ] || continue
  [ "$(readlink "$d" 2>/dev/null)" = "$SKILL_SRC" ] && continue
  [ -d "$d" ] && mv "$d" "$d.bak-$(date +%Y%m%d-%H%M%S)"
  ln -s "$SKILL_SRC" "$d" && echo "skills-link $d ✓"
done
echo "完成：OpenCode 为唯一标准源"
