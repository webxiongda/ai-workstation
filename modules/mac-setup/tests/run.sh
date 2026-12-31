#!/usr/bin/env bash
# 在临时沙箱里测试 mac-setup 的 export / install：用假的 brew / npm / uv / fnm / node，
# 不碰真实 HOME、不联网、不改仓库里的清单。
set -uo pipefail
SRC_MODULE="$(cd "$(dirname "$0")/.." && pwd)"
SRC_REPO="$(cd "$SRC_MODULE/../.." && pwd)"
PASS=0; FAIL=0
ok()   { PASS=$((PASS+1)); echo "  PASS $*"; }
bad()  { FAIL=$((FAIL+1)); echo "  FAIL $*"; }
check(){ if eval "$2"; then ok "$1"; else bad "$1"; fi; }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

# 仓库副本：export 会改写模块里的清单，必须在副本里跑
REPO="$SANDBOX/repo"
M="$REPO/modules/mac-setup"
mkdir -p "$REPO/scripts" "$M"
cp "$SRC_REPO/scripts/check-secrets.sh" "$REPO/scripts/"
cp -R "$SRC_MODULE/scripts" "$SRC_MODULE/apps" "$M/"
mkdir -p "$M/dotfiles" "$M/tools"
cp "$SRC_MODULE/dotfiles/.zshrc.local.example" "$M/dotfiles/"

LOG="$SANDBOX/calls.log"
BIN="$SANDBOX/bin"
mkdir -p "$BIN"
for real in jq python3 defaults; do
  p="$(command -v "$real" 2>/dev/null)" && ln -s "$p" "$BIN/$real"
done

cat > "$BIN/brew" <<EOF
#!/usr/bin/env bash
echo "brew \$*" >> "$LOG"
case "\$1 \$2" in
  "bundle dump")
    f="\${@: -1}"
    cat > "\$f" <<'BF'
tap "can1357/tap"
tap "charmbracelet/tap"
brew "can1357/tap/omp", trusted: true
brew "bat"
brew "fnm"
cask "ghostty"
npm "left-pad"
uv "ruff"
vscode "a.b"
BF
    exit 0 ;;
  "bundle install")
    f="\${@: -1}"; cp "\$f" "$SANDBOX/bundle-input.txt"; exit 0 ;;
  "list --cask")
    [ "\$3" = "already-cask" ] && exit 0; exit 1 ;;
  "install --cask")
    case "\$3" in *bad*) exit 1 ;; esac
    echo "\$3" >> "$SANDBOX/casks.txt"; exit 0 ;;
esac
exit 0
EOF
cat > "$BIN/npm" <<EOF
#!/usr/bin/env bash
echo "npm \$*" >> "$LOG"
if [ "\$1 \$2" = "ls -g" ]; then
  case "\$*" in *--json*) echo '{"dependencies":{"npm":{},"corepack":{},"@scope/cli":{},"zx":{}}}'; exit 0 ;; esac
  exit 1
fi
[ "\$1 \$2" = "install -g" ] && echo "\$3" >> "$SANDBOX/npm.txt"
exit 0
EOF
cat > "$BIN/uv" <<EOF
#!/usr/bin/env bash
echo "uv \$*" >> "$LOG"
if [ "\$1 \$2" = "tool list" ]; then printf 'tool-a v1.0\n- tool-a\n'; exit 0; fi
[ "\$1 \$2" = "tool install" ] && echo "\$3" >> "$SANDBOX/uv.txt"
exit 0
EOF
cat > "$BIN/fnm" <<EOF
#!/usr/bin/env bash
echo "fnm \$*" >> "$LOG"
exit 0
EOF
cat > "$BIN/node" <<'EOF'
#!/usr/bin/env bash
echo v24.1.0
EOF
chmod +x "$BIN"/*
export PATH="$BIN:/usr/bin:/bin:/usr/sbin:/sbin"

# 源机器：dotfiles 里有本机 HOME 路径，.zshrc 是软链（模拟旧 mac-setup 的软链方式）
SRC_HOME="$SANDBOX/src-home"
mkdir -p "$SRC_HOME/.config/ghostty" "$SRC_HOME/dotrepo" "$SANDBOX/Applications"
printf 'export PATH="%s/.local/bin:$PATH"\n# zshrc-marker\n' "$SRC_HOME" > "$SRC_HOME/dotrepo/zshrc"
ln -s "$SRC_HOME/dotrepo/zshrc" "$SRC_HOME/.zshrc"
printf '[user]\n\tname = tester\n[credential]\n\thelper = !/opt/homebrew/bin/gh auth git-credential\n' > "$SRC_HOME/.gitconfig"
printf 'format = "$all"\n' > "$SRC_HOME/.config/starship.toml"
printf 'font-size = 14\nworking-directory = %s/code\n' "$SRC_HOME" > "$SRC_HOME/.config/ghostty/config"
for pair in "Google Chrome:com.google.Chrome" "Odd Tool:dev.example.odd" "Safari:com.apple.Safari"; do
  app="$SANDBOX/Applications/${pair%%:*}.app"
  mkdir -p "$app/Contents"
  defaults write "$app/Contents/Info" CFBundleIdentifier "${pair#*:}"
  defaults write "$app/Contents/Info" CFBundleShortVersionString "1.0"
done

echo "[1] export：清单与 dotfiles"
out="$(MAC_SETUP_HOME="$SRC_HOME" MAC_SETUP_APP_DIRS="$SANDBOX/Applications" bash "$M/scripts/export.sh" 2>&1)"; rc=$?
check "退出码 0" "[ $rc -eq 0 ]"
check "Brewfile 保留 formula / tap / cask" "grep -q '^brew \"bat\"' '$M/Brewfile' && grep -q '^tap \"charmbracelet/tap\"' '$M/Brewfile' && grep -q '^cask \"ghostty\"' '$M/Brewfile'"
check "Brewfile 排除已卸载的 omp 与它的 tap" "! grep -q 'can1357' '$M/Brewfile'"
check "Brewfile 去掉 npm / uv / vscode 条目" "! grep -qE '^(npm|uv|vscode) ' '$M/Brewfile'"
check "能映射的应用补进 cask（Chrome → google-chrome）" "grep -q '^cask \"google-chrome\"' '$M/Brewfile'"
check "无 cask 的应用进 manual-apps.md，系统应用不列" "grep -q 'Odd Tool' '$M/apps/manual-apps.md' && ! grep -q Safari '$M/apps/manual-apps.md'"
check "node 版本" "[ \"\$(cat '$M/tools/node-version.txt')\" = 24.1.0 ]"
check "npm 全局包去掉 npm / corepack" "[ \"\$(cat '$M/tools/npm-globals.txt' | tr '\n' ' ')\" = '@scope/cli zx ' ]"
check "uv 工具" "[ \"\$(cat '$M/tools/uv-tools.txt')\" = tool-a ]"
check "跟随软链导出 .zshrc 真实内容" "[ -f '$M/dotfiles/.zshrc' ] && [ ! -L '$M/dotfiles/.zshrc' ] && grep -q zshrc-marker '$M/dotfiles/.zshrc'"
check "HOME 路径换成 __HOME__" "grep -q '__HOME__/.local/bin' '$M/dotfiles/.zshrc' && grep -q '__HOME__/code' '$M/dotfiles/.config/ghostty/config' && ! grep -rq '$SRC_HOME' '$M/dotfiles'"
check "gitconfig 的 gh 路径去掉 /opt/homebrew" "grep -q 'helper = !gh auth git-credential' '$M/dotfiles/.gitconfig'"

echo "[2] export 反例：dotfile 含凭据时失败"
fake_token="ghp_""$(printf 'a%.0s' $(seq 1 30))"
cp "$SRC_HOME/.config/starship.toml" "$SANDBOX/starship.ok"
printf 'token = "%s"\n' "$fake_token" >> "$SRC_HOME/.config/starship.toml"
MAC_SETUP_HOME="$SRC_HOME" MAC_SETUP_APP_DIRS="$SANDBOX/Applications" bash "$M/scripts/export.sh" >/dev/null 2>&1; rc=$?
check "退出码非 0" "[ $rc -ne 0 ]"
cp "$SANDBOX/starship.ok" "$SRC_HOME/.config/starship.toml"
MAC_SETUP_HOME="$SRC_HOME" MAC_SETUP_APP_DIRS="$SANDBOX/Applications" bash "$M/scripts/export.sh" >/dev/null 2>&1

# 安装测试用固定的 Brewfile，覆盖「已装 cask」场景
cat > "$M/Brewfile" <<'BF'
tap "charmbracelet/tap"
brew "can1357/tap/omp", trusted: true
brew "bat"
cask "already-cask"
cask "ghostty"
cask "google-chrome"
BF
# 安装阶段只认沙箱里的应用目录（里面有 Google Chrome.app）
export MAC_SETUP_APP_DIRS="$SANDBOX/Applications"
printf 'tool-a\ntool-b\n' > "$M/tools/uv-tools.txt"

echo "[3] install：全新机器"
NEW_HOME="$SANDBOX/new-home"
mkdir -p "$NEW_HOME"
: > "$LOG"
MAC_SETUP_HOME="$NEW_HOME" bash "$M/scripts/install.sh" >"$SANDBOX/out3.txt" 2>&1; rc=$?
check "退出码 0" "[ $rc -eq 0 ]"
check "formula 清单不含 cask 与 omp" "grep -q 'brew \"bat\"' '$SANDBOX/bundle-input.txt' && ! grep -qE '^cask |omp' '$SANDBOX/bundle-input.txt'"
check "缺的 cask 安装，brew 已装的跳过" "[ \"\$(cat '$SANDBOX/casks.txt')\" = ghostty ]"
check "同名 .app 已存在的 cask 跳过（Google Chrome）" "grep -q '已存在 Google Chrome.app' '$SANDBOX/out3.txt'"
check "fnm 安装并设为默认 Node 版本" "grep -q 'fnm install 24.1.0' '$LOG' && grep -q 'fnm default 24.1.0' '$LOG'"
check "npm 全局包安装" "[ \"\$(cat '$SANDBOX/npm.txt' | tr '\n' ' ')\" = '@scope/cli zx ' ]"
check "uv：已装的跳过，缺的安装" "[ \"\$(cat '$SANDBOX/uv.txt')\" = tool-b ]"
check "dotfiles 写入且 __HOME__ 还原为新 HOME" "grep -q '$NEW_HOME/.local/bin' '$NEW_HOME/.zshrc' && grep -q '$NEW_HOME/code' '$NEW_HOME/.config/ghostty/config' && ! grep -rq __HOME__ '$NEW_HOME/.zshrc' '$NEW_HOME/.config'"
check "dotfiles 是普通文件（不是软链）" "[ -f '$NEW_HOME/.zshrc' ] && [ ! -L '$NEW_HOME/.zshrc' ]"
check ".zshrc.local 播种且权限 600" "[ -f '$NEW_HOME/.zshrc.local' ] && [ \"\$(stat -f %Lp '$NEW_HOME/.zshrc.local')\" = 600 ]"
check "全新机器无备份" "[ ! -d '$NEW_HOME/.ai-workstation/backups' ]"

echo "[4] install 再跑一次：幂等，保留本机 .zshrc.local"
echo '# my-local' >> "$NEW_HOME/.zshrc.local"
MAC_SETUP_HOME="$NEW_HOME" bash "$M/scripts/install.sh" --no-brew --no-tools >"$SANDBOX/out4.txt" 2>&1; rc=$?
check "退出码 0" "[ $rc -eq 0 ]"
check "提示未变化" "grep -q '未变化：~/.zshrc' '$SANDBOX/out4.txt'"
check "仍无备份" "[ ! -d '$NEW_HOME/.ai-workstation/backups' ]"
check ".zshrc.local 未被覆盖" "grep -q my-local '$NEW_HOME/.zshrc.local'"

echo "[5] install：已有不同内容 / 软链时先备份再替换"
OLD_HOME="$SANDBOX/old-home"
mkdir -p "$OLD_HOME/elsewhere"
echo '# old-zshrc' > "$OLD_HOME/elsewhere/zshrc"
ln -s "$OLD_HOME/elsewhere/zshrc" "$OLD_HOME/.zshrc"
echo '# old-git' > "$OLD_HOME/.gitconfig"
STAMP=fixed MAC_SETUP_HOME="$OLD_HOME" bash "$M/scripts/install.sh" --no-brew --no-tools >/dev/null 2>&1; rc=$?
B="$OLD_HOME/.ai-workstation/backups/fixed/mac-setup"
check "退出码 0" "[ $rc -eq 0 ]"
check "旧 .gitconfig 已备份" "grep -q old-git '$B/.gitconfig'"
check "旧 .zshrc 软链按原样备份" "[ -L '$B/.zshrc' ]"
check "软链被替换为普通文件，原目标不被改写" "[ ! -L '$OLD_HOME/.zshrc' ] && grep -q zshrc-marker '$OLD_HOME/.zshrc' && grep -q old-zshrc '$OLD_HOME/elsewhere/zshrc'"

echo "[6] install --dry-run：不写任何文件、不调用安装"
DRY_HOME="$SANDBOX/dry-home"
mkdir -p "$DRY_HOME"
: > "$LOG"; rm -f "$SANDBOX/casks.txt"
MAC_SETUP_HOME="$DRY_HOME" bash "$M/scripts/install.sh" --dry-run >/dev/null 2>&1; rc=$?
check "退出码 0" "[ $rc -eq 0 ]"
check "HOME 仍为空" "[ -z \"\$(ls -A '$DRY_HOME')\" ]"
check "没有真正调用 brew 安装 / npm 安装" "! grep -qE 'brew (bundle install|install)|npm install' '$LOG' && [ ! -f '$SANDBOX/casks.txt' ]"

echo "[7] install 反例：cask 安装失败时退出码非 0，其余照常完成"
printf 'cask "bad-cask"\ncask "good-cask"\n' > "$M/Brewfile"
FAIL_HOME="$SANDBOX/fail-home"; mkdir -p "$FAIL_HOME"
MAC_SETUP_HOME="$FAIL_HOME" bash "$M/scripts/install.sh" --no-tools >"$SANDBOX/out7.txt" 2>&1; rc=$?
check "退出码非 0" "[ $rc -ne 0 ]"
check "失败项被列出" "grep -q 'cask bad-cask' '$SANDBOX/out7.txt'"
check "其余 cask 仍安装" "grep -q good-cask '$SANDBOX/casks.txt'"
check "dotfiles 仍写入" "[ -f '$FAIL_HOME/.zshrc' ]"

echo "[8] 参数错误"
bash "$M/scripts/install.sh" --bogus >/dev/null 2>&1; rc=$?
check "未知参数退出码 2" "[ $rc -eq 2 ]"

echo "[9] 仓库里的真实清单"
check "真实 Brewfile 有 formula 和 cask" "grep -q '^brew ' '$SRC_MODULE/Brewfile' && grep -q '^cask ' '$SRC_MODULE/Brewfile'"
check "真实 Brewfile 不含 omp" "! grep -qE 'omp\"|can1357' '$SRC_MODULE/Brewfile'"
check "真实 dotfiles 齐全" "( for f in .zshrc .gitconfig .config/starship.toml .config/ghostty/config .zshrc.local.example; do [ -s '$SRC_MODULE/dotfiles/'\$f ] || exit 1; done )"
check "真实 dotfiles 不含本机 HOME" "! grep -rq '/Users/[^/_]*/' '$SRC_MODULE/dotfiles'"

echo
echo "结果：PASS $PASS / FAIL $FAIL"
[ "$FAIL" -eq 0 ]
