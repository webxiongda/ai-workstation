#!/usr/bin/env bash
# AI Workstation 端到端验收（E2E）
#
# 在一个临时 HOME 里完整走一遍：
#   1. config-only 安装（不碰真实 HOME）
#   2. 结构 / 权限 / 软链 / JSON / 数量检查
#   3. verify --static 健康检查
#   4. 二次安装幂等
#   5. 工作流契约：命令 → 子代理、Skill frontmatter、Ponytail 插件
#   6. OpenCode 能否加载临时配置（已安装时）
#   7. 覆盖前备份 + 自动恢复
#   8. 反例：坏 JSON / 缺 ECC / 未知参数必须失败
#   9. 真实 Agent 冒烟：写文件验证工具链（需要 opencode + Magpie 网关）
#  10. 卸载后 verify 必须失败
#
# 用法：
#   ./scripts/e2e.sh              # 有 opencode + Magpie 时自动跑冒烟
#   ./scripts/e2e.sh --no-smoke   # 跳过真实 Agent 冒烟（CI 用）
#   ./scripts/e2e.sh --smoke      # 强制跑冒烟，缺条件算失败
#   ./scripts/e2e.sh --keep       # 保留临时目录，便于排错

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SMOKE="auto"
KEEP=0
for arg in "$@"; do
  case "$arg" in
    --smoke) SMOKE="on" ;;
    --no-smoke) SMOKE="off" ;;
    --keep) KEEP=1 ;;
    -h|--help) sed -n '2,20p' "$0" | sed 's/^# //'; exit 0 ;;
    *) echo "未知参数：$arg" >&2; exit 2 ;;
  esac
done

TMP="$(mktemp -d "${TMPDIR:-/tmp}/ai-workstation-e2e.XXXXXX")"
T_HOME="$TMP/home"
STATE="$TMP/state"
LAST_LOG="$TMP/last.log"
OC="$T_HOME/.config/opencode"
mkdir -p "$T_HOME" "$STATE" "$TMP/logs"

PASS=0
FAIL=0
SKIP=0
FAIL_NAMES=""

ok()   { PASS=$((PASS + 1)); printf '%s\n' "✓ $*"; }
bad()  { FAIL=$((FAIL + 1)); FAIL_NAMES="$FAIL_NAMES $*"; printf '%s\n' "✗ $*"; }
skip() { SKIP=$((SKIP + 1)); printf '%s\n' "- SKIP $*"; }
section() { printf '\n== %s ==\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

cleanup() {
  if [ "$KEEP" = "1" ]; then
    printf '\n临时目录已保留：%s\n' "$TMP"
  else
    rm -rf "$TMP"
  fi
}
trap cleanup EXIT

show_log() { sed -n '1,120p' "$LAST_LOG" 2>/dev/null | sed 's/^/    /'; }

assert_file() { if [ -f "$1" ]; then ok "文件存在: ${1#$TMP/}"; else bad "缺少文件: $1"; fi; }
assert_dir()  { if [ -d "$1" ]; then ok "目录存在: ${1#$TMP/}"; else bad "缺少目录: $1"; fi; }
assert_absent() { if [ ! -e "$1" ]; then ok "已移除: ${1#$TMP/}"; else bad "仍然存在: $1"; fi; }
assert_contains() { if grep -qF -- "$2" "$1" 2>/dev/null; then ok "包含「$2」: ${1#$TMP/}"; else bad "缺少「$2」: $1"; fi; }
assert_link() {
  if [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; then
    ok "软链: ${1#$TMP/} -> ${2#$TMP/}"
  else
    bad "软链不对: $1（期望 $2）"
  fi
}

hash_file() {
  if have shasum; then shasum -a 256 "$1" | awk '{print $1}'
  elif have sha256sum; then sha256sum "$1" | awk '{print $1}'
  else wc -c <"$1" | tr -d ' '
  fi
}

file_mode() {
  if stat -f '%Lp' "$1" >/dev/null 2>&1; then stat -f '%Lp' "$1"; else stat -c '%a' "$1"; fi
}

run_limited() {
  local secs="$1"; shift
  if have timeout; then timeout "$secs" "$@"
  elif have gtimeout; then gtimeout "$secs" "$@"
  else "$@"
  fi
}

run_bootstrap() {
  AI_WORKSTATION_TARGET_HOME="$T_HOME" \
  AI_WORKSTATION_STATE_HOME="$STATE" \
    bash "$ROOT/bootstrap.sh" "$@" >"$LAST_LOG" 2>&1
}

run_verify_static() {
  AI_WORKSTATION_TARGET_HOME="$T_HOME" bash "$ROOT/verify.sh" --static >"$LAST_LOG" 2>&1
}

run_verify_integrations() {
  AI_WORKSTATION_TARGET_HOME="$T_HOME" bash "$ROOT/verify.sh" --integrations-only --static >"$LAST_LOG" 2>&1
}

fingerprint() {
  local dir="$1"
  find "$dir" -type f 2>/dev/null | sort | while IFS= read -r f; do
    printf 'F %s %s\n' "${f#$dir/}" "$(hash_file "$f")"
  done
  find "$dir" -type l 2>/dev/null | sort | while IFS= read -r l; do
    printf 'L %s %s\n' "${l#$dir/}" "$(readlink "$l")"
  done
}

json_assert() {
  local mode="$1" file="$2" key="$3" expect="${4:-}"
  python3 - "$mode" "$file" "$key" "$expect" <<'PY'
import json
import sys

mode, path, key, expect = sys.argv[1:5]
try:
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
except Exception as exc:
    print(exc)
    raise SystemExit(1)

cur = data
for part in key.split("."):
    cur = cur.get(part) if isinstance(cur, dict) else None

if mode == "len":
    value = cur if isinstance(cur, (list, dict)) else []
    print(len(value))
    raise SystemExit(0 if len(value) >= int(expect) else 1)
if mode == "contains":
    value = cur if isinstance(cur, list) else []
    print("yes" if any(isinstance(x, str) and x.endswith(expect) for x in value) else "no")
    raise SystemExit(0 if any(isinstance(x, str) and x.endswith(expect) for x in value) else 1)
if mode == "unique":
    value = cur if isinstance(cur, list) else []
    raise SystemExit(0 if len(value) == len(set(map(str, value))) else 1)
if mode == "startswith":
    raise SystemExit(0 if isinstance(cur, str) and cur.startswith(expect) else 1)
if mode == "no-enabled":
    value = cur if isinstance(cur, dict) else {}
    raise SystemExit(1 if any(isinstance(v, dict) and "enabled" in v for v in value.values()) else 0)
print(f"unknown mode: {mode}")
raise SystemExit(2)
PY
}

REAL_CFG="$HOME/.config/opencode/opencode.json"
REAL_BEFORE=""
[ -f "$REAL_CFG" ] && REAL_BEFORE="$(hash_file "$REAL_CFG")"

echo "AI Workstation E2E"
echo "仓库: $ROOT"
echo "临时 HOME: $T_HOME"
echo "冒烟: $SMOKE"

# ---------------------------------------------------------------- 1. 安装
section "1. 全新安装（临时 HOME）"
if run_bootstrap --config-only --yes --no-verify; then
  ok "bootstrap --config-only 成功"
else
  bad "bootstrap --config-only 失败"
  show_log
fi

# ---------------------------------------------------------------- 2. 结构
section "2. 安装结果"
assert_file "$OC/AGENTS.md"
assert_file "$OC/AGENTS.local.md"
assert_file "$OC/AGENTS.ecc.md"
assert_file "$OC/opencode.json"
assert_file "$OC/cli.json"
assert_file "$T_HOME/.config/ai-workstation/integrations.json"
assert_file "$T_HOME/.config/ai-agent-stack/ai-stack.zsh"

mode="$(file_mode "$OC/AGENTS.local.md" 2>/dev/null || echo unknown)"
if [ "$mode" = "600" ]; then ok "AGENTS.local.md 权限 600"; else bad "AGENTS.local.md 权限是 $mode（期望 600）"; fi

if json_assert len "$OC/opencode.json" "mcp.servers" 6; then ok "MCP servers >= 6"; else bad "MCP servers 不足 6"; fi
if json_assert no-enabled "$OC/opencode.json" "mcp.servers"; then ok "MCP 是 V2 形状（无 enabled）"; else bad "MCP 出现 V1 enabled 字段"; fi
if json_assert contains "$OC/opencode.json" "instructions" "AGENTS.ecc.md"; then ok "opencode.json 加载 ECC 纪律"; else bad "opencode.json 未加载 ECC 纪律"; fi
if json_assert contains "$OC/opencode.json" "plugins" "/modules/ponytail/.opencode/plugins"; then ok "Ponytail 插件已注册"; else bad "Ponytail 插件未注册"; fi
if json_assert startswith "$OC/opencode.json" "model" "magpie/"; then ok "默认模型走 Magpie"; else bad "默认模型不是 magpie/ 前缀"; fi

skills_count="$(find "$OC/skills" -name SKILL.md 2>/dev/null | wc -l | tr -d ' ')"
agents_count="$(find "$OC/agents" -name '*.md' 2>/dev/null | wc -l | tr -d ' ')"
ecc_skills="$(find "$OC/skills" -maxdepth 1 -type l -name 'ecc-*' 2>/dev/null | wc -l | tr -d ' ')"
ecc_agents="$(find "$OC/agents" -maxdepth 1 -name 'ecc-*.md' 2>/dev/null | wc -l | tr -d ' ')"
ecc_commands="$(find "$OC/commands" -maxdepth 1 -name 'ecc-*.md' 2>/dev/null | wc -l | tr -d ' ')"
[ "${skills_count:-0}" -ge 50 ] && ok "Skills: $skills_count 个" || bad "Skills 不足: ${skills_count:-0}"
[ "${agents_count:-0}" -ge 10 ] && ok "子代理: $agents_count 个" || bad "子代理不足: ${agents_count:-0}"
[ "$ecc_skills" -ge 12 ] && ok "ECC Skills: $ecc_skills 个" || bad "ECC Skills 不足: $ecc_skills"
[ "$ecc_agents" -ge 10 ] && ok "ECC Agents: $ecc_agents 个" || bad "ECC Agents 不足: $ecc_agents"
[ "$ecc_commands" -ge 10 ] && ok "ECC Commands: $ecc_commands 个" || bad "ECC Commands 不足: $ecc_commands"

# 个人配置层（mac-setup / ai-profile / ide-config）
profile_skills="$(find "$ROOT/modules/ai-profile/opencode/skills" -mindepth 2 -maxdepth 2 -name SKILL.md 2>/dev/null | wc -l | tr -d ' ')"
personal_missing=0
for d in "$ROOT/modules/ai-profile/opencode/skills"/*/; do
  [ -f "$OC/skills/$(basename "$d")/SKILL.md" ] || personal_missing=$((personal_missing + 1))
done
[ "$personal_missing" = "0" ] && ok "个人 Skills 全部导入（$profile_skills 个）" || bad "个人 Skills 缺 $personal_missing 个"
if sed "s#__HOME__/#$T_HOME/#g" "$ROOT/modules/mac-setup/dotfiles/.zshrc" | cmp -s - "$T_HOME/.zshrc"; then
  ok ".zshrc 与仓库快照一致（HOME 已还原）"
else
  bad ".zshrc 与仓库快照不一致"
fi
assert_file "$T_HOME/.zshrc.local"
assert_file "$T_HOME/.agents/tests/test_global_context.py"
assert_contains "$OC/AGENTS.md" "{{PRIVATE:"

rules=(
  "$T_HOME/.agents/AGENTS.md"
  "$T_HOME/.claude/CLAUDE.md"
  "$T_HOME/.codex/AGENTS.md"
  "$T_HOME/.gemini/GEMINI.md"
  "$T_HOME/.grok/AGENTS.md"
  "$T_HOME/.commandcode/AGENTS.md"
  "$T_HOME/.kiro/steering/AGENTS.md"
  "$T_HOME/.copilot/copilot-instructions.md"
)
for f in "${rules[@]}"; do assert_link "$f" "$OC/AGENTS.md"; done
skill_links=(
  "$T_HOME/.agents/skills"
  "$T_HOME/.claude/skills"
  "$T_HOME/.codex/skills"
  "$T_HOME/.gemini/skills"
  "$T_HOME/.grok/skills"
  "$T_HOME/.commandcode/skills"
  "$T_HOME/.kiro/skills"
)
for f in "${skill_links[@]}"; do assert_link "$f" "$OC/skills"; done

broken=0
while IFS= read -r link; do
  [ -e "$link" ] || { bad "断链: $link"; broken=1; }
done < <(find "$OC" -type l 2>/dev/null)
[ "$broken" = "0" ] && ok "配置目录没有断链"

# ---------------------------------------------------------------- 3. 健康检查
section "3. verify --static"
if run_verify_static; then
  if grep -q "FAIL 0" "$LAST_LOG"; then ok "verify --static 通过（FAIL 0）"; else bad "verify 输出没有 FAIL 0"; show_log; fi
else
  bad "verify --static 失败"
  show_log
fi

# ---------------------------------------------------------------- 4. 幂等
section "4. 二次安装幂等"
FP1="$(fingerprint "$OC")"
sleep 1
if run_bootstrap --config-only --yes --no-verify; then ok "第二次安装成功"; else bad "第二次安装失败"; show_log; fi
FP2="$(fingerprint "$OC")"
if [ "$FP1" = "$FP2" ]; then ok "二次安装后配置无变化"; else bad "二次安装改动了配置"; fi
if json_assert unique "$OC/opencode.json" "instructions"; then ok "instructions 无重复"; else bad "instructions 有重复"; fi
if json_assert unique "$OC/opencode.json" "plugins"; then ok "plugins 无重复"; else bad "plugins 有重复"; fi

# ---------------------------------------------------------------- 5. 工作流契约
section "5. 工作流契约"
for marker in "交付铁律" "安全红线" "OpenCode V2" "Lessons" "最小可用修改"; do
  assert_contains "$OC/AGENTS.md" "$marker"
done
for marker in "计划先行" "测试先行" "验证闭环"; do
  assert_contains "$OC/AGENTS.ecc.md" "$marker"
done

routing_ok=1
for cmd in "$OC"/commands/ecc-*.md; do
  [ -f "$cmd" ] || continue
  agent="$(awk '/^agent:[[:space:]]*/{print $2; exit}' "$cmd")"
  [ -n "$agent" ] || continue
  [ "$agent" = "build" ] && continue
  [ -f "$OC/agents/$agent.md" ] || { bad "命令 $(basename "$cmd") 指向不存在的子代理: $agent"; routing_ok=0; }
done
[ "$routing_ok" = "1" ] && ok "ECC 命令 → 子代理路由全部存在"

font_ok=1
for f in "$OC"/skills/ecc-*/SKILL.md "$OC"/agents/ecc-*.md; do
  [ -f "$f" ] || continue
  head -1 "$f" | grep -q '^---$' || { bad "缺少 frontmatter: ${f#$OC/}"; font_ok=0; }
  grep -q '^description:' "$f" || { bad "缺少 description: ${f#$OC/}"; font_ok=0; }
done
[ "$font_ok" = "1" ] && ok "ECC Skill / Agent frontmatter 完整"

PONY="$ROOT/modules/ponytail/.opencode/plugins"
assert_file "$PONY/index.js"
assert_file "$ROOT/modules/ponytail/package.json"

if have opencode; then
  if ( HOME="$T_HOME" XDG_CONFIG_HOME="$T_HOME/.config" run_limited 30 opencode --standalone models ) >"$LAST_LOG" 2>&1; then
    if grep -q '^magpie/' "$LAST_LOG"; then ok "OpenCode 能加载临时配置（models）"; else bad "OpenCode models 没有 magpie 模型"; show_log; fi
  else
    bad "OpenCode 加载临时配置失败"
    show_log
  fi
else
  skip "opencode 未安装，跳过配置加载"
fi

# ---------------------------------------------------------------- 6. 备份恢复
section "6. 覆盖前备份 + 自动恢复"
printf '\n<!-- e2e-mutated -->\n' >> "$OC/AGENTS.md"
sleep 1
if run_bootstrap --config-only --yes --no-verify; then ok "覆盖已修改文件成功"; else bad "覆盖已修改文件失败"; show_log; fi
if grep -rlF -- "e2e-mutated" "$STATE/backups" "$T_HOME/.ai-agent-stack/backups" >/dev/null 2>&1; then
  ok "被覆盖内容已进备份"
else
  bad "备份目录找不到被覆盖内容"
fi
if grep -qF -- "e2e-mutated" "$OC/AGENTS.md"; then bad "AGENTS.md 没有被恢复"; else ok "AGENTS.md 已恢复为仓库版本"; fi

# ---------------------------------------------------------------- 7. 反例
section "7. 反例"
cp "$OC/opencode.json" "$TMP/opencode.json.good"
printf '{ broken json\n' > "$OC/opencode.json"
if run_verify_static; then bad "坏 JSON 竟然通过 verify"; else ok "坏 JSON 按预期失败"; fi
cp "$TMP/opencode.json.good" "$OC/opencode.json"

rm -f "$OC/AGENTS.ecc.md"
if run_verify_integrations; then bad "缺 ECC 纪律竟然通过 verify"; else ok "缺 ECC 纪律按预期失败"; fi
run_bootstrap --config-only --yes --no-verify >/dev/null 2>&1 || true
assert_file "$OC/AGENTS.ecc.md"

rm -f "$OC/skills/ecc-coding-standards"
if run_verify_integrations; then bad "缺 ECC Skill 竟然通过 verify"; else ok "缺 ECC Skill 按预期失败"; fi
run_bootstrap --config-only --yes --no-verify >/dev/null 2>&1 || true
assert_file "$OC/skills/ecc-coding-standards/SKILL.md"

if run_bootstrap --definitely-not-a-real-flag; then bad "未知参数竟然被接受"; else ok "未知参数按预期拒绝"; fi

DRY_HOME="$TMP/dry-home"
mkdir -p "$DRY_HOME"
if AI_WORKSTATION_TARGET_HOME="$DRY_HOME" AI_WORKSTATION_STATE_HOME="$TMP/dry-state" \
   bash "$ROOT/bootstrap.sh" --config-only --dry-run --yes --no-terminal >"$LAST_LOG" 2>&1; then
  ok "dry-run 执行成功"
else
  bad "dry-run 执行失败"
  show_log
fi
assert_absent "$DRY_HOME/.config/opencode"

# ---------------------------------------------------------------- 8. Agent 冒烟
section "8. 真实 Agent 冒烟"
smoke_ready=1
[ "$SMOKE" = "off" ] && smoke_ready=0
have opencode || smoke_ready=0
curl -fsS --max-time 3 http://127.0.0.1:3425/v1/models >/dev/null 2>&1 || smoke_ready=0

if [ "$smoke_ready" = "0" ] && [ "$SMOKE" = "on" ]; then
  bad "强制冒烟但缺少 opencode 或 Magpie 网关"
elif [ "$smoke_ready" = "0" ]; then
  skip "缺少 opencode 或 Magpie 网关，跳过真实 Agent 冒烟"
else
  model="$(python3 - "$OC/opencode.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    print(json.load(f).get("model", ""))
PY
)"
  SMOKE_DIR="$TMP/smoke"
  mkdir -p "$SMOKE_DIR"
  if ( cd "$SMOKE_DIR" && HOME="$T_HOME" XDG_CONFIG_HOME="$T_HOME/.config" \
       run_limited 150 opencode --standalone run --auto --model "$model" \
       "Use the write tool to create a file named smoke.txt with exactly E2E_OK, then reply DONE." \
     ) >"$LAST_LOG" 2>&1; then
    ok "OpenCode Agent 调用成功（$model）"
  else
    bad "OpenCode Agent 调用失败"
    show_log
  fi
  if [ -f "$SMOKE_DIR/smoke.txt" ] && grep -qx "E2E_OK" "$SMOKE_DIR/smoke.txt"; then
    ok "Agent 真实写入 smoke.txt"
  else
    bad "Agent 没有正确写入 smoke.txt"
    show_log
  fi
fi

# ---------------------------------------------------------------- 9. 真实 HOME 隔离
section "9. 真实 HOME 隔离"
if [ -n "$REAL_BEFORE" ]; then
  REAL_AFTER="$(hash_file "$REAL_CFG")"
  if [ "$REAL_BEFORE" = "$REAL_AFTER" ]; then ok "真实 HOME 的 opencode.json 未被写入"; else bad "E2E 写入了真实 HOME 的 opencode.json"; fi
else
  skip "真实 HOME 没有 opencode.json"
fi

# ---------------------------------------------------------------- 10. 卸载
section "10. 卸载后验证必须失败"
if AI_STACK_TARGET_HOME="$T_HOME" AI_STACK_HOME="$STATE/stack-uninstall" \
   bash "$ROOT/modules/ai-agent-stack/uninstall.sh" --yes >"$LAST_LOG" 2>&1; then
  ok "uninstall 执行成功"
else
  bad "uninstall 执行失败"
  show_log
fi
assert_absent "$OC"
assert_absent "$T_HOME/.agents/AGENTS.md"
if grep -qF "# >>> ai-agent-stack >>>" "$T_HOME/.zshrc" 2>/dev/null; then bad ".zshrc 集成块未移除"; else ok ".zshrc 集成块已移除"; fi
if run_verify_static; then bad "卸载后 verify 竟然通过"; else ok "卸载后 verify 按预期失败"; fi

# ---------------------------------------------------------------- 汇总
echo
echo "======================================"
printf '结果: PASS %s / FAIL %s / SKIP %s\n' "$PASS" "$FAIL" "$SKIP"
if [ "$FAIL" -gt 0 ]; then
  echo "失败项:$FAIL_NAMES"
  exit 1
fi
echo "E2E 通过。"
exit 0
