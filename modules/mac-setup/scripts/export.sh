#!/usr/bin/env bash
# 从当前机器导出软件清单、全局工具和 dotfiles 到本模块。改完配置后跑一次，再提交。
# 用法：./scripts/export.sh
# 测试用环境变量：MAC_SETUP_HOME（源 HOME）、MAC_SETUP_APP_DIRS（空格分隔的应用目录）
set -euo pipefail
source "$(dirname "$0")/lib.sh"

SRC_HOME="$TARGET_HOME"
# 由 ai-workstation 其他层安装的应用（ai-agent-stack / ide-config），不算「需手动安装」。
MANAGED_ELSEWHERE='^(com\.trycua\.driver|com\.citrolabs\.ego\.lite|ai\.l0ng\.openidea|com\.yetone\.magpie)$'

# ── 1. Homebrew：tap / formula / 已装 cask ─────────────────────────────
if have brew; then
  tmp="$(mktemp)"
  # 本机若残留不受信任的 tap，dump 会在 stderr 报错但仍输出其余条目。
  brew bundle dump --force --file "$tmp" 2>/dev/null || true
  # npm / uv / vscode 条目交给 install.sh 在 Node、uv 就绪后统一安装。
  grep -vE '^(npm|uv|vscode|go|cargo|mas) ' "$tmp" | grep -vE "$BREW_EXCLUDE_REGEX" > "$MODULE_ROOT/Brewfile" || true
  rm -f "$tmp"
  ok "Brewfile：$(grep -c '^brew ' "$MODULE_ROOT/Brewfile" || true) formula，$(grep -c '^cask ' "$MODULE_ROOT/Brewfile" || true) cask"
else
  warn "未找到 brew，保留现有 Brewfile"
fi

# ── 2. 已装应用清单：能映射到 cask 的补进 Brewfile，其余进 manual-apps.md ──
tmp_casks="$(mktemp)"
{
  printf 'name\tversion\tbundle_id\tcask\n'
  for dir in $APP_DIRS; do
    for app in "$dir"/*.app; do
      [ -d "$app" ] || continue
      name="$(basename "$app" .app)"
      bid="$(defaults read "$app/Contents/Info" CFBundleIdentifier 2>/dev/null || true)"
      ver="$(defaults read "$app/Contents/Info" CFBundleShortVersionString 2>/dev/null || true)"
      cask="-"
      if [ -n "$bid" ]; then
        cask="$(awk -F'\t' -v id="$bid" '$1==id{print $2; exit}' "$MODULE_ROOT/apps/cask-map.tsv")"
        [ -n "$cask" ] || cask="-"
      fi
      printf '%s\t%s\t%s\t%s\n' "$name" "${ver:--}" "${bid:--}" "$cask"
      [ "$cask" != "-" ] && printf '%s\n' "$cask" >> "$tmp_casks"
    done
  done
} > "$MODULE_ROOT/apps/installed-apps.tsv"

touch "$MODULE_ROOT/Brewfile"
while IFS= read -r cask; do
  [ -n "$cask" ] || continue
  grep -q "^cask \"$cask\"" "$MODULE_ROOT/Brewfile" || printf 'cask "%s"\n' "$cask" >> "$MODULE_ROOT/Brewfile"
done < <(LC_ALL=C sort -u "$tmp_casks")
rm -f "$tmp_casks"
ok "应用清单：$(($(wc -l < "$MODULE_ROOT/apps/installed-apps.tsv") - 1)) 个"

{
  printf '# 无法用 Homebrew 还原的应用\n\n'
  printf '由 `scripts/export.sh` 生成。这些应用来自官网 / App Store / 自带安装器，没有映射到 cask。\n'
  printf '新机器按此表手动安装；找到 cask 后把 `Bundle ID<TAB>cask` 补进 `apps/cask-map.tsv`。\n\n'
  printf '| 应用 | 版本 | Bundle ID |\n|---|---|---|\n'
  awk -F'\t' -v skip="$MANAGED_ELSEWHERE" 'NR>1 && $4=="-" && $3 !~ /^com\.apple\./ && $3 !~ skip {printf "| %s | %s | `%s` |\n", $1, $2, $3}' \
    "$MODULE_ROOT/apps/installed-apps.tsv"
  printf '\n由 ai-workstation 其他层自动安装（不用手动装）：Magpie / Cua Driver / ego lite（ai-agent-stack `--full`）、OpenIDEA（ide-config）。\n'
} > "$MODULE_ROOT/apps/manual-apps.md"
ok "manual-apps.md 已更新"

# ── 3. Node / npm / uv ───────────────────────────────────────────────
mkdir -p "$MODULE_ROOT/tools"
if have node; then
  node -v | sed 's/^v//' > "$MODULE_ROOT/tools/node-version.txt"
else
  warn "未找到 node，保留现有 node-version.txt"
fi
if have npm && have jq; then
  npm ls -g --depth=0 --json 2>/dev/null | jq -r '.dependencies // {} | keys[]' \
    | grep -vE '^(npm|corepack)$' | LC_ALL=C sort > "$MODULE_ROOT/tools/npm-globals.txt" || true
fi
if have uv; then
  uv tool list 2>/dev/null | awk 'NF==2 && $2 ~ /^v/ {print $1}' | LC_ALL=C sort > "$MODULE_ROOT/tools/uv-tools.txt" || true
fi
ok "工具清单：node $(cat "$MODULE_ROOT/tools/node-version.txt" 2>/dev/null || echo '?')，npm $(wc -l < "$MODULE_ROOT/tools/npm-globals.txt" 2>/dev/null | tr -d ' ') 个，uv $(wc -l < "$MODULE_ROOT/tools/uv-tools.txt" 2>/dev/null | tr -d ' ') 个"

# ── 4. dotfiles：跟随软链读取真实内容，HOME 绝对路径换成 __HOME__ ─────────
for rel in "${DOTFILES[@]}"; do
  src="$SRC_HOME/$rel"
  dst="$MODULE_ROOT/dotfiles/$rel"
  [ -e "$src" ] || { warn "本机没有 ~/${rel}，跳过"; continue; }
  mkdir -p "$(dirname "$dst")"
  render_home "$src" "$dst.tmp" "$SRC_HOME/" "__HOME__/"
  mv "$dst.tmp" "$dst"
done
# credential helper 用 PATH 里的 gh，不写死 /opt/homebrew
if [ -f "$MODULE_ROOT/dotfiles/.gitconfig" ]; then
  sed -i '' 's#/opt/homebrew/bin/gh auth git-credential#gh auth git-credential#' "$MODULE_ROOT/dotfiles/.gitconfig" 2>/dev/null \
    || sed -i 's#/opt/homebrew/bin/gh auth git-credential#gh auth git-credential#' "$MODULE_ROOT/dotfiles/.gitconfig"
fi
ok "dotfiles 已更新：${DOTFILES[*]}"

# ── 5. 安全检查：命中凭据就失败，不留下可提交的结果 ───────────────────────
if grep -rIl -- "$SRC_HOME/" "$MODULE_ROOT/dotfiles" >/dev/null 2>&1; then
  die "dotfiles 里仍有本机 HOME 绝对路径：$(grep -rIl -- "$SRC_HOME/" "$MODULE_ROOT/dotfiles" | head -3)"
fi
bash "$REPO_ROOT/scripts/check-secrets.sh" "$MODULE_ROOT/Brewfile" "$MODULE_ROOT/apps" \
  "$MODULE_ROOT/tools" "$MODULE_ROOT/dotfiles" || die "发现疑似凭据，已中止；处理后重新导出"
ok "mac-setup 导出完成"
