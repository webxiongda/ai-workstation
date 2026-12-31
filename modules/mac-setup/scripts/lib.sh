#!/usr/bin/env bash
# mac-setup 公共函数：日志、备份、HOME 路径模板化、清单定义。
# install.sh / export.sh / tests/run.sh 共用，避免各写一套。
set -euo pipefail

MODULE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "$MODULE_ROOT/../.." && pwd)"

# 目标 HOME：bootstrap.sh 在临时 HOME 测试时会传 MAC_SETUP_HOME，避免写到真实 HOME。
TARGET_HOME="${MAC_SETUP_HOME:-$HOME}"
STAMP="${STAMP:-$(date +%Y%m%d-%H%M%S)}"
BACKUP_ROOT="${MAC_SETUP_BACKUP_DIR:-$TARGET_HOME/.ai-workstation/backups/$STAMP/mac-setup}"
DRY_RUN="${DRY_RUN:-0}"
# 判断应用是否已安装时查找的目录（空格分隔；测试时指向沙箱）。
APP_DIRS="${MAC_SETUP_APP_DIRS:-/Applications $TARGET_HOME/Applications}"

# 要同步的 dotfiles（相对 HOME 的路径；仓库里放在 dotfiles/ 下的同名路径）。
# 新增一项只需在这里加一行，install / export / 测试会一起生效。
DOTFILES=(
  ".zshrc"
  ".gitconfig"
  ".config/starship.toml"
  ".config/ghostty/config"
)

# 永不导出 / 安装的 Homebrew 条目（已按用户要求彻底卸载的工具）。
BREW_EXCLUDE_REGEX='^(tap "can1357/tap"|brew "can1357/tap/omp"|brew "omp")'

info() { printf '\033[36m›\033[0m %s\n' "$*"; }
ok()   { printf '\033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '\033[33m!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[31m✗\033[0m %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# 覆盖任何文件前先整份备份，备份路径保留相对 HOME 的结构，方便对照恢复。
backup_path() {
  local target="$1"
  [ -e "$target" ] || [ -L "$target" ] || return 0
  local rel="${target#"$TARGET_HOME"/}"
  local dest="$BACKUP_ROOT/$rel"
  mkdir -p "$(dirname "$dest")"
  cp -RP "$target" "$dest"
  info "已备份 $target → $dest"
}

# 把文件里的 HOME 绝对路径换成 __HOME__（导出）或反过来（安装）。
# 用 python 做字面量替换，避免 sed 对路径里的特殊字符转义出错。
render_home() {
  local src="$1" dst="$2" from="$3" to="$4"
  python3 - "$src" "$dst" "$from" "$to" <<'PY'
import pathlib, sys
src, dst, old, new = sys.argv[1:5]
data = pathlib.Path(src).read_bytes()
try:
    text = data.decode("utf-8")
except UnicodeDecodeError:
    pathlib.Path(dst).write_bytes(data)
    raise SystemExit(0)
pathlib.Path(dst).write_text(text.replace(old, new), encoding="utf-8")
PY
}
