#!/usr/bin/env bash
# 在临时 HOME 沙箱里测试 export / install，不碰真实配置。
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0; FAIL=0
ok()   { PASS=$((PASS+1)); echo "  PASS $*"; }
bad()  { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
check(){ if eval "$2"; then ok "$1"; else bad "$1"; fi; }

REAL_HOME="$HOME"
SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
export HOME="$SANDBOX/home"
mkdir -p "$HOME"
export VSCODE_USER_DIR="$HOME/Library/Application Support/Code/User"
export VSCODE_DOT_DIR="$HOME/.vscode"
export JETBRAINS_DIR="$HOME/Library/Application Support/JetBrains"
export OPENIDEA_DIR="$HOME/Library/Application Support/ai.l0ng.openidea"
export APPS_DIR="$SANDBOX/Applications"
mkdir -p "$APPS_DIR"
OI="$OPENIDEA_DIR/settings.toml"

# 假的 code 命令：记录安装的扩展；名字含 bad 的返回失败
FAKE_CODE="$SANDBOX/code"
cat > "$FAKE_CODE" <<EOF
#!/usr/bin/env bash
if [[ "\$1" == --list-extensions ]]; then printf 'b.ext\na.ext\n'; exit 0; fi
if [[ "\$1" == --install-extension ]]; then
  [[ "\$2" == *bad* ]] && exit 1
  echo "\$2" >> "$SANDBOX/installed.txt"; exit 0
fi
EOF
chmod +x "$FAKE_CODE"
export CODE_BIN="$FAKE_CODE"

echo "[1] install：全新机器（默认导入 VSCode + OpenIDEA，不碰 IDEA）"
out="$(bash "$ROOT/scripts/install.sh" --no-apps 2>&1)"; rc=$?
check "退出码 0" "[[ $rc -eq 0 ]]"
check "settings.json 已导入且 __HOME__ 已还原" "[[ -s '$VSCODE_USER_DIR/settings.json' ]] && ! grep -q __HOME__ '$VSCODE_USER_DIR/settings.json' && diff -q <(sed 's#__HOME__/#$HOME/#g' '$ROOT/vscode/settings.json') '$VSCODE_USER_DIR/settings.json' >/dev/null"
check "snippets 已导入" "[[ -f '$VSCODE_USER_DIR/snippets/vue.json' ]]"
check "argv.json 不含 crash-reporter-id" "! grep -q crash-reporter-id '$VSCODE_DOT_DIR/argv.json'"
n_exp=$(grep -cv '^\s*$' "$ROOT/vscode/extensions.txt")
check "扩展全部安装（$n_exp 个）" "[[ \$(wc -l < '$SANDBOX/installed.txt') -eq $n_exp ]]"
check "OpenIDEA settings.toml 已导入" "[[ -s '$OI' ]] && grep -q 'custom.vscodemac' '$OI'"
check "OpenIDEA __HOME__ 已还原" "! grep -q __HOME__ '$OI' && grep -q '$HOME/Library/Java' '$OI'"
check "OpenIDEA settings.toml 权限 600" "[[ \$(stat -f %Lp '$OI') == 600 ]]"
check "默认不导入 IDEA" "[[ ! -d '$JETBRAINS_DIR' ]]"
check "首次安装无备份" "[[ ! -d '$HOME/.ide-config-backup' ]]"

echo "[2] install --only idea：IDEA 旧配置仍可单独导入"
bash "$ROOT/scripts/install.sh" --no-apps --only idea >/dev/null 2>&1; rc=$?
IDEA_DST="$JETBRAINS_DIR/$(cat "$ROOT/idea/VERSION")"
check "退出码 0" "[[ $rc -eq 0 ]]"
check "IDEA 目录按 VERSION 创建" "[[ -d '$IDEA_DST' ]]"
check "IDEA 键位已导入" "[[ -f '$IDEA_DST/keymaps/VSCodeMac.xml' && -f '$IDEA_DST/options/mac/keymap.xml' ]]"
check "__HOME__ 已还原为新 HOME" "grep -q '$HOME/.m2' '$IDEA_DST/options/path.macros.xml' && ! grep -rq __HOME__ '$IDEA_DST/options'"
check "--only idea 不改 VSCode 扩展" "[[ \$(wc -l < '$SANDBOX/installed.txt') -eq $n_exp ]]"

echo "[3] install：已有配置时先备份再覆盖，保留非同步文件"
echo '{"old":true}' > "$VSCODE_USER_DIR/settings.json"
echo 'old = 1' > "$OI"
echo '<keep/>' > "$IDEA_DST/options/recentProjects.xml"
out="$(bash "$ROOT/scripts/install.sh" --no-apps --no-extensions 2>&1)"; rc=$?
bash "$ROOT/scripts/install.sh" --no-apps --only idea >/dev/null 2>&1
check "退出码 0" "[[ $rc -eq 0 ]]"
check "旧 VSCode settings 已备份" "grep -rq '\"old\":true' '$HOME/.ide-config-backup'"
check "旧 OpenIDEA settings 已备份" "grep -rq 'old = 1' '$HOME/.ide-config-backup'"
check "VSCode settings 被覆盖为仓库版本" "diff -q <(sed 's#__HOME__/#$HOME/#g' '$ROOT/vscode/settings.json') '$VSCODE_USER_DIR/settings.json' >/dev/null"
check "OpenIDEA settings 被覆盖为仓库版本" "diff -q <(sed 's#__HOME__/#$HOME/#g' '$ROOT/openidea/settings.toml') '$OI' >/dev/null"
check "本机 recentProjects.xml 被保留" "[[ -f '$IDEA_DST/options/recentProjects.xml' ]]"

echo "[4] install：已有更新版本 IDEA 目录时导入到最新版本"
mkdir -p "$JETBRAINS_DIR/IntelliJIdea2099.1"
bash "$ROOT/scripts/install.sh" --no-apps --only idea >/dev/null 2>&1
check "导入到 IntelliJIdea2099.1" "[[ -f '$JETBRAINS_DIR/IntelliJIdea2099.1/keymaps/VSCodeMac.xml' ]]"

echo "[5] 反例：参数错误必须失败"
bash "$ROOT/scripts/install.sh" --only foo >/dev/null 2>&1; rc=$?
check "--only foo 退出码非 0" "[[ $rc -ne 0 ]]"
bash "$ROOT/scripts/install.sh" --what >/dev/null 2>&1; rc=$?
check "未知参数退出码非 0" "[[ $rc -ne 0 ]]"

echo "[6] 边界：扩展安装失败不中断"
cp -R "$ROOT" "$SANDBOX/repo" && rm -rf "$SANDBOX/repo/.git"
printf 'good.one\nbad.one\n\n# comment\n' > "$SANDBOX/repo/vscode/extensions.txt"
out="$(bash "$SANDBOX/repo/scripts/install.sh" --no-apps --only vscode 2>&1)"; rc=$?
check "退出码 0" "[[ $rc -eq 0 ]]"
check "报告 成功 1 失败 1" "grep -q '成功 1，失败 1' <<< \"\$out\""

echo "[7] OpenIDEA.app 自动安装（假 curl）"
FAKEBIN="$SANDBOX/fakebin"; mkdir -p "$FAKEBIN" "$SANDBOX/pkg/OpenIDEA.app/Contents"
tar -czf "$SANDBOX/pkg.tar.gz" -C "$SANDBOX/pkg" OpenIDEA.app
cat > "$FAKEBIN/curl" <<EOF
#!/usr/bin/env bash
[[ -n "\${CURL_FAIL:-}" ]] && exit 22
while [[ \$# -gt 0 ]]; do
  echo "\$1" >> "$SANDBOX/curl.log"
  if [[ "\$1" == -o ]]; then cp "$SANDBOX/pkg.tar.gz" "\$2"; fi
  shift
done
EOF
chmod +x "$FAKEBIN/curl"
PATH="$FAKEBIN:$PATH" bash "$ROOT/scripts/install.sh" --only openidea >/dev/null 2>&1; rc=$?
check "退出码 0" "[[ $rc -eq 0 ]]"
check "OpenIDEA.app 已装到 Applications" "[[ -d '$APPS_DIR/OpenIDEA.app' ]]"
check "下载地址指向 l0ng-ai/openidea 的 Release" "grep -q 'l0ng-ai/openidea/releases/latest/download/OpenIDEA_' '$SANDBOX/curl.log'"
rm -rf "$APPS_DIR/OpenIDEA.app"
out="$(CURL_FAIL=1 PATH="$FAKEBIN:$PATH" bash "$ROOT/scripts/install.sh" --only openidea 2>&1)"; rc=$?
check "下载失败时不中断，提示手动安装，配置照常导入" "[[ $rc -eq 0 ]] && grep -q '手动从' <<< \"\$out\" && [[ -s '$OI' ]]"

echo "[8] export：从沙箱导出"
EXPORT_OUT="$SANDBOX/export"
OUT_DIR="$EXPORT_OUT" bash "$ROOT/scripts/export.sh" >/dev/null 2>&1; rc=$?
check "退出码 0" "[[ $rc -eq 0 ]]"
check "扩展列表已排序" "[[ \$(head -1 '$EXPORT_OUT/vscode/extensions.txt') == a.ext ]]"
check "IDEA VERSION 取最新目录" "[[ \$(cat '$EXPORT_OUT/idea/VERSION') == IntelliJIdea2099.1 ]]"
check "不导出 recentProjects.xml" "[[ ! -e '$EXPORT_OUT/idea/options/recentProjects.xml' ]]"
check "OpenIDEA 已导出，HOME 换成占位符" "grep -q '__HOME__/Library/Java' '$EXPORT_OUT/openidea/settings.toml' && ! grep -qF '$HOME/' '$EXPORT_OUT/openidea/settings.toml'"

echo "[9] export：本机没装 VSCode / IDEA 时保留仓库里已有的备份"
EXP3="$SANDBOX/export3"; mkdir -p "$EXP3/vscode" "$EXP3/idea"
echo keep > "$EXP3/vscode/settings.json"; echo keep > "$EXP3/idea/VERSION"
printf 'a = 1\n[general]\nlastRunVersion = "9"\n' > "$OI"
OUT_DIR="$EXP3" VSCODE_USER_DIR="$SANDBOX/nope" JETBRAINS_DIR="$SANDBOX/nope" bash "$ROOT/scripts/export.sh" >/dev/null 2>&1; rc=$?
check "退出码 0" "[[ $rc -eq 0 ]]"
check "vscode/ idea/ 未被删除" "grep -q keep '$EXP3/vscode/settings.json' && grep -q keep '$EXP3/idea/VERSION'"
check "OpenIDEA 导出时去掉 lastRunVersion" "grep -q 'a = 1' '$EXP3/openidea/settings.toml' && ! grep -q lastRunVersion '$EXP3/openidea/settings.toml'"

echo "[10] 反例：配置里有明文凭据时 export 必须失败"
echo '{"github.token": "x", "my.apiKey": "abcdef123456"}' > "$VSCODE_USER_DIR/settings.json"  # gitleaks:allow 反例用的假凭据
OUT_DIR="$SANDBOX/export2" bash "$ROOT/scripts/export.sh" >/dev/null 2>&1; rc=$?
check "VSCode 凭据被检出，退出码非 0" "[[ $rc -ne 0 ]]"
rm -rf "$VSCODE_USER_DIR"
echo 'webdav_password = "hunter2hunter2"' > "$OI"
OUT_DIR="$SANDBOX/export4" bash "$ROOT/scripts/export.sh" >/dev/null 2>&1; rc=$?
check "OpenIDEA 凭据被检出，退出码非 0" "[[ $rc -ne 0 ]]"

echo "[11] 仓库本身不含凭据和本机路径"
check "仓库里无写死的当前用户 HOME" "! grep -rqF '$REAL_HOME/' '$ROOT/vscode' '$ROOT/idea' '$ROOT/openidea'"
check "仓库配置无明文凭据" "! grep -rIniE '(password|passwd|secret|api[_-]?key|access[_-]?token)\"?[[:space:]]*[:=][[:space:]]*\"[^\"\$]{6,}' '$ROOT/vscode' '$ROOT/idea' '$ROOT/openidea'"

echo
echo "结果：PASS $PASS / FAIL $FAIL"
[[ $FAIL -eq 0 ]]
