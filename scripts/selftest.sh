#!/usr/bin/env bash
# AI Workstation 仓库自测：语法、帮助、dry-run、只装工作流、反例、安全扫描。
# 不依赖 macOS；内置模块缺失时自动跳过模块相关用例。

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0
SKIP=0
FAIL_NAMES=""

ok() { PASS=$((PASS + 1)); printf '%s\n' "✓ $*"; }
bad() { FAIL=$((FAIL + 1)); FAIL_NAMES="$FAIL_NAMES $*"; printf '%s\n' "✗ $*"; }
skip() { SKIP=$((SKIP + 1)); printf '%s\n' "- SKIP $*"; }

assert_file() { if [ -f "$1" ]; then ok "文件存在: ${1#$TMP/}"; else bad "缺少文件: $1"; fi; }
assert_contains() { if grep -qF -- "$2" "$1" 2>/dev/null; then ok "包含「$2」: ${1#$TMP/}"; else bad "缺少「$2」: $1"; fi; }
assert_not_exists() { if [ ! -e "$1" ]; then ok "不存在（符合预期）: ${1#$TMP/}"; else bad "不应存在: $1"; fi; }

scan_repo() {
  local pattern="$1"
  # 只扫本仓库自有文件；modules/ 是内置上游快照，由各自上游负责。
  if command -v rg >/dev/null 2>&1; then
    rg -n -I --hidden -e "$pattern" "$ROOT" \
      -g '!.git' -g '!.git/**' -g '!node_modules/**' -g '!modules/**' 2>/dev/null
  else
    find "$ROOT" -type f ! -path '*/.git/*' ! -path '*/node_modules/*' ! -path '*/modules/*' -print0 \
      | xargs -0 grep -n -I -E "$pattern" 2>/dev/null
  fi
}

MODULES_OK=1
for m in terminal-setup ai-agent-stack reqflow; do
  [ -n "$(ls -A "$ROOT/modules/$m" 2>/dev/null)" ] || MODULES_OK=0
done
INTEGRATIONS_OK=1
for m in ECC ponytail; do
  [ -n "$(ls -A "$ROOT/modules/$m" 2>/dev/null)" ] || INTEGRATIONS_OK=0
done

echo "== 1. 脚本语法 =="
for f in "$ROOT/bootstrap.sh" "$ROOT/verify.sh" "$ROOT"/lib/*.sh "$ROOT"/scripts/*.sh; do
  [ -f "$f" ] || continue
  if bash -n "$f" 2>/dev/null; then ok "bash -n ${f#$ROOT/}"; else bad "bash -n 失败: ${f#$ROOT/}"; fi
done
if python3 -c 'import ast, pathlib, sys; ast.parse(pathlib.Path(sys.argv[1]).read_text())' "$ROOT/scripts/install-integrations.py" 2>/dev/null; then
  ok "python 语法: scripts/install-integrations.py"
else
  bad "python 语法失败: scripts/install-integrations.py"
fi

echo
echo "== 2. 帮助与文档 =="
if bash "$ROOT/bootstrap.sh" --help >/dev/null 2>&1; then ok "bootstrap --help 正常"; else bad "bootstrap --help 失败"; fi
if bash "$ROOT/verify.sh" --help >/dev/null 2>&1; then ok "verify --help 正常"; else bad "verify --help 失败"; fi
assert_contains "$ROOT/bootstrap.sh" "--terminal-only"
assert_contains "$ROOT/bootstrap.sh" "--integrations-only"
assert_contains "$ROOT/bootstrap.sh" "--workflow-only"
assert_file "$ROOT/README.md"
assert_file "$ROOT/docs/00-全景.md"
assert_file "$ROOT/docs/08-reqflow工作流.md"
assert_file "$ROOT/docs/09-组合拳.md"
assert_file "$ROOT/docs/14-ECC-Ponytail-最佳方案.md"
assert_contains "$ROOT/docs/13-模块索引.md" "本地应用清单"

echo
echo "== 3. dry-run 不写配置 =="
DRY="$TMP/dry-home"
mkdir -p "$DRY"
if ( export AI_WORKSTATION_TARGET_HOME="$DRY" AI_WORKSTATION_STATE_HOME="$TMP/dry-state"; \
     bash "$ROOT/bootstrap.sh" --config-only --dry-run --yes --no-terminal ) >"$TMP/dry.log" 2>&1; then
  ok "dry-run 执行成功"
else
  bad "dry-run 执行失败"
  sed -n '1,80p' "$TMP/dry.log" | sed 's/^/    /'
fi
assert_not_exists "$DRY/.config/opencode"

echo
echo "== 4. 只装工作流 =="
WF="$TMP/wf-home"
if [ "$MODULES_OK" = "1" ]; then
  if ( export AI_WORKSTATION_TARGET_HOME="$WF" AI_WORKSTATION_STATE_HOME="$TMP/wf-state"; \
       bash "$ROOT/bootstrap.sh" --workflow-only --yes --no-verify ) >"$TMP/wf.log" 2>&1; then
    ok "workflow-only 执行成功"
  else
    bad "workflow-only 执行失败"
    sed -n '1,100p' "$TMP/wf.log" | sed 's/^/    /'
  fi
  assert_file "$WF/.local/bin/reqflow"
  assert_file "$WF/.config/opencode/skills/reqflow/SKILL.md"
  assert_file "$WF/.config/opencode/skills/reqflow-intake/SKILL.md"
  assert_file "$WF/.config/opencode/skills/reqflow-closeout/SKILL.md"
  assert_contains "$WF/.zshrc" "# >>> ai-workstation >>>"

  echo
  echo "== 5. verify --workflow-only 正例 =="
  if AI_WORKSTATION_TARGET_HOME="$WF" bash "$ROOT/verify.sh" --workflow-only >"$TMP/verify-wf.log" 2>&1; then
    ok "verify --workflow-only 通过"
    tail -1 "$TMP/verify-wf.log" | sed 's/^/    /'
  else
    bad "verify --workflow-only 失败"
    sed -n '1,120p' "$TMP/verify-wf.log" | sed 's/^/    /'
  fi
else
  skip "内置模块缺失，跳过 workflow-only 用例"
fi

echo
echo "== 5.1 ECC + Ponytail 集成 =="
INT="$TMP/int-home"
if [ "$INTEGRATIONS_OK" = "1" ]; then
  if python3 "$ROOT/scripts/install-integrations.py" \
      --root "$ROOT" --target-home "$INT" --backup-dir "$TMP/int-backup" \
      --ecc-dir "$ROOT/modules/ECC" --ponytail-dir "$ROOT/modules/ponytail" \
      --selection "$ROOT/payload/integrations/ecc/selection.json" >"$TMP/int.log" 2>&1; then
    ok "integrations 安装成功"
  else
    bad "integrations 安装失败"
    sed -n '1,100p' "$TMP/int.log" | sed 's/^/    /'
  fi
  assert_file "$INT/.config/opencode/skills/ecc-coding-standards/SKILL.md"
  assert_file "$INT/.config/opencode/agents/ecc-planner.md"
  assert_file "$INT/.config/opencode/agents/ecc-tdd-guide.md"
  assert_file "$INT/.config/opencode/agents/ecc-a11y-architect.md"
  assert_file "$INT/.config/opencode/commands/ecc-plan.md"
  assert_file "$INT/.config/opencode/commands/ecc-security-scan.md"
  assert_file "$INT/.config/opencode/AGENTS.ecc.md"
  assert_file "$INT/.config/ai-workstation/integrations.json"
  assert_not_exists "$INT/.config/opencode/agents/planner.md"
  assert_contains "$INT/.config/opencode/commands/ecc-plan.md" "agent: ecc-planner"
  assert_contains "$INT/.config/opencode/commands/ecc-tdd.md" "agent: ecc-tdd-guide"
  assert_contains "$INT/.config/opencode/opencode.json" "AGENTS.ecc.md"
  assert_contains "$INT/.config/opencode/opencode.json" "modules/ponytail/.opencode/plugins"
  if [ -x "$INT/.local/bin/ecc-security-scan" ]; then
    ok "ecc-security-scan 可执行"
  else
    bad "ecc-security-scan 不可执行"
  fi

  # 幂等：第二次安装不应失败
  if python3 "$ROOT/scripts/install-integrations.py" \
      --root "$ROOT" --target-home "$INT" --backup-dir "$TMP/int-backup-2" \
      --ecc-dir "$ROOT/modules/ECC" --ponytail-dir "$ROOT/modules/ponytail" \
      --selection "$ROOT/payload/integrations/ecc/selection.json" >"$TMP/int2.log" 2>&1; then
    ok "integrations 二次安装幂等"
  else
    bad "integrations 二次安装失败"
    sed -n '1,80p' "$TMP/int2.log" | sed 's/^/    /'
  fi

  echo
  echo "== 5.2 verify --integrations-only 正例 =="
  if AI_WORKSTATION_TARGET_HOME="$INT" bash "$ROOT/verify.sh" --integrations-only >"$TMP/verify-int.log" 2>&1; then
    ok "verify --integrations-only 通过"
    tail -1 "$TMP/verify-int.log" | sed 's/^/    /'
  else
    bad "verify --integrations-only 失败"
    sed -n '1,120p' "$TMP/verify-int.log" | sed 's/^/    /'
  fi
else
  skip "ECC / Ponytail 内置模块缺失，跳过集成用例"
fi

echo
echo "== 5.3 AgentShield 包装脚本 =="
mkdir -p "$TMP/fake-bin" "$TMP/scan-target"
cat > "$TMP/fake-bin/agentshield" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" > "${FAKE_AGENTSHIELD_ARGS:-/dev/null}"
FAKE
chmod +x "$TMP/fake-bin/agentshield"
if PATH="$TMP/fake-bin:$PATH" FAKE_AGENTSHIELD_ARGS="$TMP/agentshield-args.txt" \
   bash "$ROOT/scripts/security-scan.sh" "$TMP/scan-target" >/dev/null 2>&1; then
  ok "security-scan 调用 agentshield"
else
  bad "security-scan 调用失败"
fi
assert_contains "$TMP/agentshield-args.txt" "scan --path"
assert_contains "$TMP/agentshield-args.txt" "$TMP/scan-target"

echo
echo "== 5.4 config-only 全链路（临时 HOME） =="
if [ "$MODULES_OK" = "1" ] && [ "$INTEGRATIONS_OK" = "1" ]; then
  CFG="$TMP/cfg-home"
  REAL_CFG="$HOME/.config/opencode/opencode.json"
  BEFORE=""
  if [ -f "$REAL_CFG" ] && command -v shasum >/dev/null 2>&1; then
    BEFORE="$(shasum "$REAL_CFG" | awk '{print $1}')"
  fi
  if ( export AI_WORKSTATION_TARGET_HOME="$CFG" AI_WORKSTATION_STATE_HOME="$TMP/cfg-state"; \
       bash "$ROOT/bootstrap.sh" --config-only --no-gui --yes --no-verify ) >"$TMP/cfg.log" 2>&1; then
    ok "config-only 全链路执行成功"
  else
    bad "config-only 全链路执行失败"
    sed -n '1,120p' "$TMP/cfg.log" | sed 's/^/    /'
  fi
  assert_file "$CFG/.config/opencode/AGENTS.md"
  assert_file "$CFG/.config/opencode/agents/ecc-planner.md"
  assert_file "$CFG/.config/opencode/skills/ecc-coding-standards/SKILL.md"
  assert_file "$CFG/.config/opencode/commands/ecc-plan.md"
  assert_file "$CFG/.local/bin/reqflow"
  if AI_WORKSTATION_TARGET_HOME="$CFG" bash "$ROOT/verify.sh" --static >"$TMP/verify-cfg.log" 2>&1; then
    ok "verify --static（临时 HOME）通过"
    tail -1 "$TMP/verify-cfg.log" | sed 's/^/    /'
  else
    bad "verify --static（临时 HOME）失败"
    sed -n '1,120p' "$TMP/verify-cfg.log" | sed 's/^/    /'
  fi
  AFTER=""
  if [ -n "$BEFORE" ] && [ -f "$REAL_CFG" ]; then
    AFTER="$(shasum "$REAL_CFG" | awk '{print $1}')"
  fi
  if [ -z "$BEFORE" ] || [ "$BEFORE" = "$AFTER" ]; then
    ok "真实 HOME 的 opencode.json 未被测试写入"
  else
    bad "config-only 测试写入了真实 HOME 的 opencode.json"
  fi
else
  skip "内置模块缺失，跳过 config-only 全链路用例"
fi

echo
echo "== 6. verify 反例：空 HOME 应失败 =="
EMPTY="$TMP/empty-home"
mkdir -p "$EMPTY"
if [ "$MODULES_OK" = "1" ]; then
  if AI_WORKSTATION_TARGET_HOME="$EMPTY" bash "$ROOT/verify.sh" --stack-only --static >/dev/null 2>&1; then
    bad "空 HOME 的 verify 竟然通过（反例未生效）"
  else
    ok "空 HOME 的 verify 按预期失败"
  fi
else
  skip "内置模块缺失，跳过空 HOME 反例"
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
echo "== 8. 仓库自身安全扫描 =="
owned_paths=("$ROOT/bootstrap.sh" "$ROOT/verify.sh" "$ROOT/README.md" "$ROOT/AGENTS.md" \
  "$ROOT/PLAN.md" "$ROOT/CONTRIBUTING.md" "$ROOT/docs" "$ROOT/scripts" "$ROOT/payload" "$ROOT/lib")
if bash "$ROOT/scripts/check-secrets.sh" "${owned_paths[@]}" >"$TMP/scan.log" 2>&1; then
  ok "仓库未发现常见明文凭据"
else
  bad "仓库发现疑似凭据"
  sed -n '1,60p' "$TMP/scan.log" | sed 's/^/    /'
fi

# 拆开拼接，避免自测脚本自身被扫描命中
P1="熊""阔彪"
P2="47.""93.15.207"
P3="oc_""eb08"
P4="ou_""b7f5"
P5="/Users/""polarbear"
pattern="$P1|$P2|$P3|$P4|$P5"
hits="$(scan_repo "$pattern" || true)"
if [ -z "$hits" ]; then
  ok "未发现个人标识 / 本机绝对路径"
else
  bad "发现个人标识："
  printf '%s\n' "$hits" | sed -n '1,20p' | sed 's/^/    /'
fi

echo
echo "== 9. README 文档链接 =="
missing_link=0
while IFS= read -r rel; do
  [ -e "$ROOT/$rel" ] || { bad "README 链接不存在: $rel"; missing_link=1; }
done < <(grep -oE '\]\(docs/[^)#]+\.md\)' "$ROOT/README.md" 2>/dev/null | sed 's/](//; s/)$//' | sort -u)
[ "$missing_link" = "0" ] && ok "README 中的 docs 链接全部存在"

echo
echo "======================================"
printf '结果: PASS %s / FAIL %s / SKIP %s\n' "$PASS" "$FAIL" "$SKIP"
if [ "$FAIL" -gt 0 ]; then
  echo "失败项:$FAIL_NAMES"
  exit 1
fi
echo "自测通过。"
exit 0
