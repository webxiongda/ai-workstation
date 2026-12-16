#!/usr/bin/env bash
# 公共函数：日志、备份、幂等写入、参数校验。
# 兼容 macOS 自带的 bash 3.2，不使用 mapfile / 关联数组。

if [ -n "${_AI_STACK_COMMON_LOADED:-}" ]; then
  return 0
fi
_AI_STACK_COMMON_LOADED=1

BOLD=$'\033[1m'
DIM=$'\033[2m'
RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
BLUE=$'\033[34m'
CYAN=$'\033[36m'
NC=$'\033[0m'

# 这些变量可以在调用脚本前用环境变量覆盖，方便自测。
AI_STACK_HOME="${AI_STACK_HOME:-$HOME/.ai-agent-stack}"
TARGET_HOME="${AI_STACK_TARGET_HOME:-$HOME}"
DRY_RUN="${DRY_RUN:-0}"
ASSUME_YES="${ASSUME_YES:-0}"
CONFIG_ONLY="${CONFIG_ONLY:-0}"
WITH_GUI="${WITH_GUI:-0}"
WITH_DEV_TOOLS="${WITH_DEV_TOOLS:-1}"
SKIP_VERIFY="${SKIP_VERIFY:-0}"
PROFILE="${PROFILE:-team}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC2034  # 由调用脚本使用
export REPO_ROOT
export REPO_ROOT
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$AI_STACK_HOME/backups/$STAMP"

log()  { printf '%s\n' "$*"; }
info() { printf '%s\n' "${BLUE}==>${NC} $*"; }
ok()   { printf '%s\n' "${GREEN}✓${NC} $*"; }
warn() { printf '%s\n' "${YELLOW}!${NC} $*" >&2; }
err()  { printf '%s\n' "${RED}✗${NC} $*" >&2; }
dim()  { printf '%s\n' "${DIM}$*${NC}"; }

step() {
  printf '\n%s\n' "${BOLD}${CYAN}━━ $* ━━${NC}"
}

die() {
  err "$*"
  exit 1
}

have() {
  command -v "$1" >/dev/null 2>&1
}

# 打印并执行；--dry-run 时只打印。
run() {
  if [ "$DRY_RUN" = "1" ]; then
    printf '%s\n' "${DIM}[dry-run] $*${NC}"
    return 0
  fi
  "$@"
}

# 只读命令的安全包装：失败返回 1，不触发 set -e。
try() {
  "$@" >/dev/null 2>&1
}

confirm() {
  local prompt="${1:-继续?}"
  if [ "$ASSUME_YES" = "1" ]; then
    return 0
  fi
  if [ ! -t 0 ]; then
    warn "非交互环境，跳过需要确认的操作：$prompt（加 --yes 可自动确认）"
    return 1
  fi
  local answer=""
  printf '%s [y/N] ' "$prompt"
  read -r answer
  case "$answer" in
    y|Y|yes|YES) return 0 ;;
    *) return 1 ;;
  esac
}

# 备份一个文件/目录到 ~/.ai-agent-stack/backups/<时间戳>/<相对目标 HOME 的路径>
backup_path() {
  local src="$1"
  local rel="${2:-}"
  [ -e "$src" ] || [ -L "$src" ] || return 0
  if [ -z "$rel" ]; then
    rel="${src#$TARGET_HOME/}"
    rel="${rel#/}"
  fi
  [ -n "$rel" ] || rel="$(basename "$src")"
  local dst="$BACKUP_DIR/$rel"
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] backup $src -> $dst"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  cp -R "$src" "$dst" 2>/dev/null || cp "$src" "$dst"
  dim "已备份 $src -> $dst"
}

# 复制文件；内容一致时跳过，不同先备份。
install_file() {
  local src="$1"
  local dst="$2"
  local mode="${3:-644}"
  [ -f "$src" ] || die "源文件不存在: $src"
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] install $src -> $dst"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
    dim "未变化: $dst"
    return 0
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    backup_path "$dst" "${dst#$TARGET_HOME/}"
  fi
  cp "$src" "$dst"
  chmod "$mode" "$dst" 2>/dev/null || true
}

# 合并目录；不会删除目标里已有的文件。第一次写入前整目录备份一次。
install_dir_merge() {
  local src="$1"
  local dst="$2"
  [ -d "$src" ] || die "源目录不存在: $src"
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] merge $src/ -> $dst/"
    return 0
  fi
  mkdir -p "$dst"
  if [ -d "$dst" ] && [ -n "$(ls -A "$dst" 2>/dev/null)" ]; then
    backup_path "$dst" "${dst#$TARGET_HOME/}"
  fi
  if have rsync; then
    rsync -a "$src/" "$dst/"
  else
    cp -R "$src/." "$dst/"
  fi
}

# 创建软链；目标已存在时先备份，再替换。
link_path() {
  local target="$1"
  local link="$2"
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] link $link -> $target"
    return 0
  fi
  mkdir -p "$(dirname "$link")"
  if [ -L "$link" ] && [ "$(readlink "$link")" = "$target" ]; then
    dim "软链已存在: $link"
    return 0
  fi
  if [ -e "$link" ] || [ -L "$link" ]; then
    backup_path "$link" "${link#$TARGET_HOME/}"
    if [ -d "$link" ] && [ ! -L "$link" ]; then
      rm -rf "$link"
    else
      rm -f "$link"
    fi
  fi
  ln -s "$target" "$link"
}

# 在文件里写入带标记的代码块；已存在则跳过（幂等）。
write_block() {
  local file="$1"
  local start="$2"
  local end="$3"
  local content="$4"
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] write block $start in $file"
    return 0
  fi
  mkdir -p "$(dirname "$file")"
  touch "$file"
  if grep -qF "$start" "$file"; then
    dim "代码块已存在: $file"
    return 0
  fi
  backup_path "$file" "${file#$TARGET_HOME/}"
  {
    printf '\n%s\n' "$start"
    printf '%s\n' "$content"
    printf '%s\n' "$end"
  } >> "$file"
}

# 转义 sed 替换串里的特殊字符。
sed_escape() {
  printf '%s' "$1" | sed -e 's/[&|\\]/\\&/g'
}

render_template() {
  local src="$1"
  local dst="$2"
  shift 2
  [ -f "$src" ] || die "模板不存在: $src"
  local content
  content="$(cat "$src")"
  while [ "$#" -gt 1 ]; do
    local key="$1"
    local val="$2"
    shift 2
    content="$(printf '%s' "$content" | sed "s|{{${key}}}|$(sed_escape "$val")|g")"
  done
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] render $src -> $dst"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  if [ -f "$dst" ] && [ "$content" = "$(cat "$dst")" ]; then
    dim "未变化: $dst"
    return 0
  fi
  if [ -e "$dst" ]; then
    backup_path "$dst" "${dst#$TARGET_HOME/}"
  fi
  printf '%s\n' "$content" > "$dst"
}

version_major() {
  printf '%s' "$1" | sed -E 's/^[^0-9]*([0-9]+).*/\1/'
}

is_macos() {
  [ "$(uname -s)" = "Darwin" ]
}

is_apple_silicon() {
  [ "$(uname -m)" = "arm64" ]
}

# 在 macOS 上把 Homebrew 放进当前 shell；Linux 上按常见路径处理。
ensure_brew_shellenv() {
  if is_macos; then
    if [ -x /opt/homebrew/bin/brew ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x /usr/local/bin/brew ]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
  elif [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
  fi
}

# 读取 opencode.json 里的字符串字段（没有 python 时返回空）。
json_get() {
  local file="$1"
  local expr="$2"
  if have python3; then
    python3 - "$file" "$expr" <<'PY' 2>/dev/null
import json, sys
path, expr = sys.argv[1], sys.argv[2]
with open(path) as f:
    data = json.load(f)
cur = data
for part in expr.split('.'):
    if not part:
        continue
    cur = cur.get(part) if isinstance(cur, dict) else None
    if cur is None:
        break
if isinstance(cur, str):
    print(cur)
PY
  fi
}

# 带超时的执行：macOS 默认没有 timeout，用 perl 兜底。
run_with_timeout() {
  local seconds="$1"
  shift
  if have timeout; then
    timeout "$seconds" "$@"
  elif have gtimeout; then
    gtimeout "$seconds" "$@"
  elif have perl; then
    perl -e 'alarm shift; exec @ARGV' "$seconds" "$@"
  else
    "$@"
  fi
}
