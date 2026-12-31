#!/usr/bin/env bash
# 在临时沙箱里测试 ai-profile 的 export / install，不碰真实 HOME、不改仓库内容。
set -uo pipefail
SRC_MODULE="$(cd "$(dirname "$0")/.." && pwd)"
SRC_REPO="$(cd "$SRC_MODULE/../.." && pwd)"
PASS=0; FAIL=0
ok()   { PASS=$((PASS+1)); echo "  PASS $*"; }
bad()  { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
check(){ if eval "$2"; then ok "$1"; else bad "$1"; fi; }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
REPO="$SANDBOX/repo"
M="$REPO/modules/ai-profile"
mkdir -p "$REPO/scripts" "$M"
cp "$SRC_REPO/scripts/check-secrets.sh" "$REPO/scripts/"
cp -R "$SRC_MODULE/scripts" "$M/"

IP="203.0.113.9"
CHAT="oc_0123456789abcdef0123456789abcdef"

# ── 源机器 ──
S="$SANDBOX/src-home"
OC="$S/.config/opencode"
mkdir -p "$OC/agents" "$OC/commands" "$OC/skills/own/scripts" "$S/lib/linked" "$S/.agents/bin" "$S/.agents/tests/__pycache__" \
  "$S/.config/ai-workstation"
cat > "$OC/AGENTS.md" <<EOF
# rules
ssh root@$IP
lark --chat-id $CHAT
see $S/.agents/tests
EOF
printf '{"plugins":["file://%s/.config/opencode/plugins/x.js"]}\n' "$S" > "$OC/cli.json"
cat > "$OC/opencode.json" <<EOF
{"\$schema":"https://opencode.ai/config.json","model":"m/new","automations":false,
 "mcp":{"servers":{"git":{"type":"local","command":["$S/bin/uvx"]}}},
 "instructions":["$S/.config/opencode/AGENTS.ecc.md"],"plugins":["file://$S/p"]}
EOF
echo '# agent-a' > "$OC/agents/a.md"
echo '# ecc' > "$OC/agents/ecc-x.md"
echo '# cmd-c' > "$OC/commands/c.md"
echo '# ecc' > "$OC/commands/ecc-y.md"
printf -- '---\nname: own\n---\nrun %s/.local/bin/x\n' "$S" > "$OC/skills/own/SKILL.md"
printf '#!/bin/sh\necho hi\n' > "$OC/skills/own/scripts/run.sh"; chmod +x "$OC/skills/own/scripts/run.sh"
printf -- '---\nname: linked\n---\nlinked v1\n' > "$S/lib/linked/SKILL.md"
ln -s "$S/lib/linked" "$OC/skills/linked"
ln -s "$S/nowhere" "$OC/skills/broken"
mkdir -p "$S/ecc-src"; ln -s "$S/ecc-src" "$OC/skills/ecc-z"
printf '#!/bin/sh\necho share\n' > "$S/.agents/bin/share.sh"; chmod +x "$S/.agents/bin/share.sh"
echo 'print(1)' > "$S/.agents/tests/test_x.py"
echo 'junk' > "$S/.agents/tests/__pycache__/x.pyc"
printf '# 私有值\nECS_HOST\t%s\nCHAT_ID\t%s\n' "$IP" "$CHAT" > "$S/.config/ai-workstation/private.tsv"

export_cmd() { AI_PROFILE_HOME="$S" bash "$M/scripts/export.sh" "$@"; }

echo "[1] export：脱敏、模板化、排除生成物"
out="$(export_cmd 2>&1)"; rc=$?
check "退出码 0" "[ $rc -eq 0 ]"
check "私有值换成占位符" "grep -q '{{PRIVATE:ECS_HOST}}' '$M/opencode/AGENTS.md' && grep -q '{{PRIVATE:CHAT_ID}}' '$M/opencode/AGENTS.md'"
check "模块里没有私有值原文" "! grep -rqF '$IP' '$M/opencode' && ! grep -rqF '$CHAT' '$M/opencode'"
check "HOME 换成 __HOME__" "grep -q '__HOME__/.agents/tests' '$M/opencode/AGENTS.md' && ! grep -rqF '$S/' '$M/opencode' '$M/agents-home' '$M/manifest.json'"
check "settings.json 去掉 mcp / instructions / plugins" "python3 -c \"import json,sys;d=json.load(open('$M/opencode/settings.json'));sys.exit(0 if d['model']=='m/new' and not {'mcp','instructions','plugins'}&d.keys() else 1)\""
check "agents / commands 排除 ecc-*" "[ -f '$M/opencode/agents/a.md' ] && [ -f '$M/opencode/commands/c.md' ] && [ ! -e '$M/opencode/agents/ecc-x.md' ] && [ ! -e '$M/opencode/commands/ecc-y.md' ]"
check "Skills：自有 + 软链内容导出，ecc-* 与断链跳过" "[ -f '$M/opencode/skills/own/SKILL.md' ] && grep -q 'linked v1' '$M/opencode/skills/linked/SKILL.md' && [ ! -e '$M/opencode/skills/ecc-z' ] && [ ! -e '$M/opencode/skills/broken' ]"
check "软链 Skill 是真实目录，来源记在 manifest（__HOME__ 模板）" "[ ! -L '$M/opencode/skills/linked' ] && grep -q '\"linked\": \"__HOME__/lib/linked\"' '$M/manifest.json'"
check "Skill 脚本保留执行权限" "[ -x '$M/opencode/skills/own/scripts/run.sh' ]"
check "~/.agents 脚本与自测导出，__pycache__ 排除" "[ -x '$M/agents-home/bin/share.sh' ] && [ -f '$M/agents-home/tests/test_x.py' ] && [ ! -e '$M/agents-home/tests/__pycache__' ]"
check "提示断链被跳过" "printf '%s' \"\$out\" | grep -q 'broken（断链）'"

echo "[2] export 反例：没有 private.tsv 时，规则里的公网 IP / 飞书 ID 会被拦下，仓库内容不变"
cp "$M/opencode/AGENTS.md" "$SANDBOX/agents.before"
export_cmd --private "$SANDBOX/none.tsv" >"$SANDBOX/out2.txt" 2>&1; rc=$?
check "退出码非 0" "[ $rc -ne 0 ]"
check "报出疑似公网 IPv4 与飞书会话 ID" "grep -q '疑似公网 IPv4' '$SANDBOX/out2.txt' && grep -q '疑似飞书会话 ID' '$SANDBOX/out2.txt'"
check "失败时不改写模块" "cmp -s '$SANDBOX/agents.before' '$M/opencode/AGENTS.md'"

echo "[3] export 反例：子代理里有凭据时失败"
printf 'token %s\n' "ghp_""$(printf 'b%.0s' $(seq 1 30))" >> "$OC/agents/a.md"
export_cmd >/dev/null 2>&1; rc=$?
check "退出码非 0" "[ $rc -ne 0 ]"
echo '# agent-a' > "$OC/agents/a.md"
export_cmd >/dev/null 2>&1

echo "[4] install：全新机器（带 private.tsv）"
N="$SANDBOX/new-home"
mkdir -p "$N/.config/ai-workstation"
cp "$S/.config/ai-workstation/private.tsv" "$N/.config/ai-workstation/"
AI_PROFILE_HOME="$N" bash "$M/scripts/install.sh" >"$SANDBOX/out4.txt" 2>&1; rc=$?
NOC="$N/.config/opencode"
check "退出码 0" "[ $rc -eq 0 ]"
check "AGENTS.md 私有值还原、HOME 换成新 HOME" "grep -qF 'root@$IP' '$NOC/AGENTS.md' && grep -qF '$CHAT' '$NOC/AGENTS.md' && grep -qF '$N/.agents/tests' '$NOC/AGENTS.md' && ! grep -q '__HOME__\|PRIVATE' '$NOC/AGENTS.md'"
check "cli.json 路径换成新 HOME" "grep -qF '$N/.config/opencode/plugins/x.js' '$NOC/cli.json'"
check "opencode.json 带上个人设置" "python3 -c \"import json,sys;d=json.load(open('$NOC/opencode.json'));sys.exit(0 if d['model']=='m/new' and d['automations'] is False else 1)\""
check "Skills 复制（软链来源在新机器不存在时退回复制）" "[ -f '$NOC/skills/own/SKILL.md' ] && [ -d '$NOC/skills/linked' ] && [ ! -L '$NOC/skills/linked' ]"
check "Skill 内 HOME 换成新 HOME" "grep -qF '$N/.local/bin/x' '$NOC/skills/own/SKILL.md'"
check "子代理 / 命令导入" "[ -f '$NOC/agents/a.md' ] && [ -f '$NOC/commands/c.md' ]"
check "~/.agents 脚本可执行" "[ -x '$N/.agents/bin/share.sh' ] && [ -f '$N/.agents/tests/test_x.py' ]"
check "全新机器没有备份" "[ ! -d '$N/.ai-workstation/backups' ]"

echo "[5] install 再跑一次：幂等"
AI_PROFILE_HOME="$N" bash "$M/scripts/install.sh" >"$SANDBOX/out5.txt" 2>&1; rc=$?
check "退出码 0 且变更 0 处" "[ $rc -eq 0 ] && grep -q '变更 0 处' '$SANDBOX/out5.txt'"

echo "[6] install：已有 opencode.json 时只合并个人设置，保留机器相关键并备份"
E="$SANDBOX/exist-home"
EOC="$E/.config/opencode"
mkdir -p "$EOC/skills/own" "$EOC/skills/ecc-keep" "$E/lib/linked"
echo '{"model":"m/old","mcp":{"servers":{"keep":{}}},"instructions":["keep.md"],"plugins":["keep"]}' > "$EOC/opencode.json"
echo 'stale' > "$EOC/skills/own/SKILL.md"
echo 'stale-extra' > "$EOC/skills/own/extra.txt"
echo 'ecc' > "$EOC/skills/ecc-keep/SKILL.md"
printf -- '---\nname: linked\n---\nlinked live\n' > "$E/lib/linked/SKILL.md"
mkdir -p "$EOC/skills/linked"; echo 'old copy' > "$EOC/skills/linked/SKILL.md"
AI_PROFILE_HOME="$E" bash "$M/scripts/install.sh" --backup-dir "$SANDBOX/bk" >"$SANDBOX/out6.txt" 2>&1; rc=$?
check "退出码 0" "[ $rc -eq 0 ]"
check "model 换成个人设置，mcp / instructions / plugins 保留" "python3 -c \"import json,sys;d=json.load(open('$EOC/opencode.json'));sys.exit(0 if d['model']=='m/new' and 'keep' in d['mcp']['servers'] and d['instructions']==['keep.md'] and d['plugins']==['keep'] else 1)\""
check "旧 opencode.json 已备份" "grep -q 'm/old' '$SANDBOX/bk/.config/opencode/opencode.json'"
check "旧 Skill 备份后整体替换（多余旧文件清掉）" "grep -q stale '$SANDBOX/bk/.config/opencode/skills/own/SKILL.md' && ! grep -q stale '$EOC/skills/own/SKILL.md' && [ ! -e '$EOC/skills/own/extra.txt' ]"
check "软链来源存在时恢复为软链" "[ -L '$EOC/skills/linked' ] && grep -q 'linked live' '$EOC/skills/linked/SKILL.md'"
check "ecc-* 不被改动" "grep -qx ecc '$EOC/skills/ecc-keep/SKILL.md'"
check "没有 private.tsv 时提示未还原的占位符" "grep -q '私有值未还原' '$SANDBOX/out6.txt' && grep -q 'ECS_HOST' '$SANDBOX/out6.txt'"
check "未还原的占位符原样保留" "grep -q '{{PRIVATE:ECS_HOST}}' '$EOC/AGENTS.md'"

echo "[7] install --dry-run：不写文件"
D="$SANDBOX/dry-home"; mkdir -p "$D"
AI_PROFILE_HOME="$D" bash "$M/scripts/install.sh" --dry-run >"$SANDBOX/out7.txt" 2>&1; rc=$?
check "退出码 0" "[ $rc -eq 0 ]"
check "HOME 仍为空" "[ -z \"\$(ls -A '$D')\" ]"
check "打印了将写入的文件" "grep -q 'dry-run.*AGENTS.md' '$SANDBOX/out7.txt'"

echo "[8] 反例：private.tsv 格式错误时失败"
printf 'bad line without tab\n' > "$SANDBOX/bad.tsv"
AI_PROFILE_HOME="$D" bash "$M/scripts/install.sh" --private "$SANDBOX/bad.tsv" >/dev/null 2>&1; rc=$?
check "退出码非 0" "[ $rc -ne 0 ]"

echo "[9] 仓库里的真实快照"
check "AGENTS.md / settings.json / manifest 存在" "[ -s '$SRC_MODULE/opencode/AGENTS.md' ] && [ -s '$SRC_MODULE/opencode/settings.json' ] && [ -s '$SRC_MODULE/manifest.json' ]"
check "Skills 不少于 60 个且不含 ecc-*" "[ \$(find '$SRC_MODULE/opencode/skills' -mindepth 2 -maxdepth 2 -name SKILL.md | wc -l) -ge 60 ] && [ -z \"\$(ls '$SRC_MODULE/opencode/skills' | grep '^ecc-')\" ]"
check "不含本机 HOME 路径" "! grep -rqF '$HOME/' '$SRC_MODULE/opencode' '$SRC_MODULE/agents-home' '$SRC_MODULE/manifest.json'"
REAL_PRIVATE="$HOME/.config/ai-workstation/private.tsv"
if [ -f "$REAL_PRIVATE" ]; then
  leaked=0
  while IFS=$'\t' read -r key value; do
    case "$key" in ''|\#*) continue ;; esac
    grep -rqF -- "$value" "$SRC_MODULE/opencode" "$SRC_MODULE/agents-home" && { leaked=1; echo "    泄漏：$key"; }
  done < "$REAL_PRIVATE"
  check "不含本机 private.tsv 里的任何私有值" "[ $leaked -eq 0 ]"
else
  echo "  SKIP 本机没有 private.tsv，跳过私有值泄漏检查"
fi

echo
echo "结果：PASS $PASS / FAIL $FAIL"
[ "$FAIL" -eq 0 ]
