#!/usr/bin/env bash
# 仓库自测：语法、JSON、部署、幂等、静态验证、反例、密钥扫描。
# 不依赖 macOS，可在 Linux CI 上跑。

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0
FAIL_NAMES=""

ok()   { PASS=$((PASS + 1)); printf '%s\n' "✓ $*"; }
bad()  { FAIL=$((FAIL + 1)); FAIL_NAMES="$FAIL_NAMES $*"; printf '%s\n' "✗ $*"; }

assert_file() {
  if [ -f "$1" ]; then ok "文件存在: ${1#$TMP/}"; else bad "缺少文件: $1"; fi
}
assert_contains() {
  if grep -qF -- "$2" "$1" 2>/dev/null; then ok "包含「$2」: ${1#$TMP/}"; else bad "缺少「$2」: $1"; fi
}
assert_link() {
  if [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; then
    ok "软链正确: ${1#$TMP/}"
  else
    bad "软链错误: $1 -> $(readlink "$1" 2>/dev/null || echo '(不是软链)')"
  fi
}
assert_not_exists() {
  if [ ! -e "$1" ]; then ok "不存在（符合预期）: ${1#$TMP/}"; else bad "不应存在: $1"; fi
}

scan_repo() {
  local pattern="$1"
  if command -v rg >/dev/null 2>&1; then
    rg -n -I --hidden -e "$pattern" "$ROOT" \
      -g '!.git' -g '!.git/**' -g '!node_modules/**' 2>/dev/null
  else
    find "$ROOT" -type f ! -path '*/.git/*' ! -path '*/node_modules/*' -print0 \
      | xargs -0 grep -n -I -E "$pattern" 2>/dev/null
  fi
}

echo "== 1. 脚本语法 =="
for f in "$ROOT"/*.sh "$ROOT"/lib/*.sh "$ROOT"/scripts/*.sh; do
  [ -f "$f" ] || continue
  if bash -n "$f" 2>/dev/null; then
    ok "bash -n ${f#$ROOT/}"
  else
    bad "bash -n 失败: ${f#$ROOT/}"
  fi
done

echo
echo "== 2. JSON 与模板 =="
for f in "$ROOT/payload/opencode/opencode.json.template" "$ROOT/payload/opencode/cli.json"; do
  if [ -f "$f" ] && python3 -m json.tool "$f" >/dev/null 2>&1; then
    ok "JSON 合法: ${f#$ROOT/}"
  else
    bad "JSON 非法: ${f#$ROOT/}"
  fi
done
if [ -s "$ROOT/payload/opencode/model.default" ]; then
  ok "model.default 非空"
else
  bad "model.default 为空"
fi

echo
echo "== 3. 临时 HOME 部署（config-only） =="
export HOME="$TMP/home"
export AI_STACK_TARGET_HOME="$TMP/home"
export AI_STACK_HOME="$TMP/state"
mkdir -p "$HOME" "$AI_STACK_HOME"

if bash "$ROOT/bootstrap.sh" --config-only --yes --no-verify >"$TMP/deploy.log" 2>&1; then
  ok "bootstrap --config-only 执行成功"
else
  bad "bootstrap --config-only 执行失败"
  sed -n '1,120p' "$TMP/deploy.log" | sed 's/^/    /'
fi

OC="$HOME/.config/opencode"
assert_file "$OC/AGENTS.md"
assert_file "$OC/AGENTS.local.md"
assert_file "$OC/opencode.json"
assert_file "$OC/cli.json"
assert_file "$OC/agents/frontend.md"
assert_file "$OC/skills/orchestration/SKILL.md"
assert_link "$HOME/.agents/AGENTS.md" "$OC/AGENTS.md"
assert_link "$HOME/.agents/skills" "$OC/skills"
assert_contains "$HOME/.zshrc" '# >>> ai-agent-stack >>>'

echo
echo "== 4. 幂等：再跑一次 =="
if bash "$ROOT/bootstrap.sh" --config-only --yes --no-verify >"$TMP/deploy2.log" 2>&1; then
  ok "第二次部署执行成功"
else
  bad "第二次部署执行失败"
  sed -n '1,80p' "$TMP/deploy2.log" | sed 's/^/    /'
fi
marker_count="$(grep -cF '# >>> ai-agent-stack >>>' "$HOME/.zshrc" 2>/dev/null || true)"
if [ "${marker_count:-0}" -eq 1 ]; then
  ok "shell 集成块只有 1 个（幂等）"
else
  bad "shell 集成块重复: ${marker_count:-0}"
fi
if [ -d "$AI_STACK_HOME/backups" ]; then
  ok "备份目录已生成"
else
  bad "备份目录未生成"
fi

echo
echo "== 5. verify --static 正例 =="
if AI_STACK_TARGET_HOME="$HOME" bash "$ROOT/verify.sh" --static >"$TMP/verify.log" 2>&1; then
  ok "verify --static 通过"
  tail -1 "$TMP/verify.log" | sed 's/^/    /'
else
  bad "verify --static 失败"
  sed -n '1,120p' "$TMP/verify.log" | sed 's/^/    /'
fi

echo
echo "== 6. verify 反例：空 HOME 应失败 =="
mkdir -p "$TMP/empty-home"
if AI_STACK_TARGET_HOME="$TMP/empty-home" bash "$ROOT/verify.sh" --static >/dev/null 2>&1; then
  bad "空 HOME 的 verify 竟然通过（反例未生效）"
else
  ok "空 HOME 的 verify 按预期失败"
fi

echo
echo "== 7. 密钥扫描：反例 =="
mkdir -p "$TMP/leak"
fake_key="ghp_$(printf 'a%.0s' {1..36})"
printf 'GITHUB_TOKEN=%s\n' "$fake_key" > "$TMP/leak/leak.txt"
if bash "$ROOT/scripts/check-secrets.sh" "$TMP/leak" >/dev/null 2>&1; then
  bad "check-secrets 未检出测试 token（反例未生效）"
else
  ok "check-secrets 按预期检出测试 token"
fi

echo
echo "== 8. 仓库自身密钥扫描 =="
if bash "$ROOT/scripts/check-secrets.sh" "$ROOT" >"$TMP/scan.log" 2>&1; then
  ok "仓库未发现常见明文凭据"
else
  bad "仓库发现疑似凭据"
  sed -n '1,60p' "$TMP/scan.log" | sed 's/^/    /'
fi

echo
echo "== 9. 仓库不含个人路径 / 个人信息 =="
# 拆开拼接，避免自测脚本自身被扫描命中
P1="polar""bear"
P2="熊""阔彪"
P3="47.""93.15.207"
P4="oc_""eb08"
P5="ou_""b7f5"
P6="8675""76623"
pattern="$P1|$P2|$P3|$P4|$P5|$P6"
abs_pattern="/Users/""$P1"

hits="$(scan_repo "$pattern" || true)"
if [ -z "$hits" ]; then
  ok "未发现个人标识"
else
  bad "发现个人标识："
  printf '%s\n' "$hits" | sed -n '1,20p' | sed 's/^/    /'
fi

abs_hits="$(scan_repo "$abs_pattern" || true)"
if [ -z "$abs_hits" ]; then
  ok "仓库不含本机绝对路径"
else
  bad "仓库含绝对用户路径："
  printf '%s\n' "$abs_hits" | sed -n '1,20p' | sed 's/^/    /'
fi

echo
echo "== 10. dry-run 不写文件 =="
DRY="$TMP/dry-home"
mkdir -p "$DRY"
if ( export HOME="$DRY" AI_STACK_TARGET_HOME="$DRY" AI_STACK_HOME="$TMP/dry-state"; \
     bash "$ROOT/bootstrap.sh" --config-only --dry-run --yes --no-verify ) >/dev/null 2>&1; then
  ok "dry-run 执行成功"
else
  bad "dry-run 执行失败"
fi
assert_not_exists "$DRY/.config/opencode"

echo
echo "== 10.1 终端层 dry-run 不克隆、不写配置 =="
DRY_T="$TMP/dry-terminal-home"
TERM_T="$TMP/dry-terminal-vendor"
mkdir -p "$DRY_T"
if ( export HOME="$DRY_T" AI_STACK_TARGET_HOME="$DRY_T" AI_STACK_HOME="$TMP/dry-terminal-state" \
         TERMINAL_SETUP_DIR="$TERM_T"; \
     bash "$ROOT/bootstrap.sh" --config-only --dry-run --with-terminal --yes --no-verify ) >/dev/null 2>&1; then
  ok "终端层 dry-run 执行成功"
else
  bad "终端层 dry-run 执行失败"
fi
assert_not_exists "$DRY_T/.config/opencode"
assert_not_exists "$TERM_T"

echo
echo "== 10.2 终端层调用顺序（假的 setup.sh） =="
FAKE_HOME="$TMP/fake-terminal-home"
FAKE_TERM="$TMP/fake-terminal-setup"
mkdir -p "$FAKE_HOME" "$FAKE_TERM/configs"
cat > "$FAKE_TERM/setup.sh" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$HOME/terminal-args.txt"
printf 'eval "$(starship init zsh)"\n' >> "$HOME/.zshrc"
FAKE
if ( export HOME="$FAKE_HOME" AI_STACK_TARGET_HOME="$FAKE_HOME" AI_STACK_HOME="$TMP/fake-terminal-state" \
         TERMINAL_SETUP_DIR="$FAKE_TERM"; \
     bash "$ROOT/bootstrap.sh" --config-only --with-terminal --yes --no-verify ) >"$TMP/fake-terminal.log" 2>&1; then
  ok "终端层真实调用成功"
else
  bad "终端层真实调用失败"
  sed -n '1,80p' "$TMP/fake-terminal.log" | sed 's/^/    /'
fi
assert_file "$FAKE_HOME/terminal-args.txt"
assert_contains "$FAKE_HOME/terminal-args.txt" "--skip-node"
assert_contains "$FAKE_HOME/.zshrc" "# >>> ai-agent-stack >>>"

echo
echo "== 11. 帮助命令与文档 =="
if bash "$ROOT/bootstrap.sh" --help >/dev/null 2>&1; then ok "bootstrap --help 正常"; else bad "bootstrap --help 失败"; fi
if bash "$ROOT/verify.sh" --help >/dev/null 2>&1; then ok "verify --help 正常"; else bad "verify --help 失败"; fi
assert_contains "$ROOT/bootstrap.sh" "--with-terminal"
assert_file "$ROOT/docs/14-终端与控制台.md"
assert_contains "$ROOT/README.md" "--with-terminal"

echo
echo "======================================"
printf '结果: PASS %s / FAIL %s\n' "$PASS" "$FAIL"
if [ "$FAIL" -gt 0 ]; then
  echo "失败项:$FAIL_NAMES"
  exit 1
fi
echo "自测通过。"
exit 0
