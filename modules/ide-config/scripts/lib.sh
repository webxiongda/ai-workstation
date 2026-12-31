#!/usr/bin/env bash
# 公共变量与函数。所有路径都可以用环境变量覆盖，方便在沙箱里测试。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

VSCODE_USER_DIR="${VSCODE_USER_DIR:-$HOME/Library/Application Support/Code/User}"
VSCODE_DOT_DIR="${VSCODE_DOT_DIR:-$HOME/.vscode}"
JETBRAINS_DIR="${JETBRAINS_DIR:-$HOME/Library/Application Support/JetBrains}"
OPENIDEA_DIR="${OPENIDEA_DIR:-$HOME/Library/Application Support/ai.l0ng.openidea}"
APPS_DIR="${APPS_DIR:-/Applications}"
CODE_BIN="${CODE_BIN:-}"

# IDEA 里要同步的 options 白名单：只放可移植的偏好设置，
# 不放 recentProjects / window.state / trusted-paths / 统计 / 更新状态 / jdk.table 这类本机数据。
IDEA_OPTIONS=(
  advancedSettings.xml
  colors.scheme.xml
  console-font.xml
  debugger.xml
  diff.xml
  editor-font.xml
  filetypes.xml
  find.xml
  ide.general.xml
  ignore.xml
  IntelliLang.xml
  keymapFlags.xml
  log-categories.xml
  nodejs.xml
  path.macros.xml
  project.default.xml
  terminal-font.xml
  textmate.xml
  ui.lnf.xml
  web-types-npm-loader.xml
  mac/keymap.xml
)

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

# 找 VSCode 命令行
find_code_bin() {
  if [[ -n "$CODE_BIN" ]]; then echo "$CODE_BIN"; return; fi
  if command -v code >/dev/null 2>&1; then command -v code; return; fi
  local app="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
  [[ -x "$app" ]] && echo "$app"
}

# 找本机最新的 IDEA 配置目录（按版本号排序取最后一个）
find_idea_dir() {
  ls -d "$JETBRAINS_DIR"/IntelliJIdea* 2>/dev/null | sort -V | tail -1
}
