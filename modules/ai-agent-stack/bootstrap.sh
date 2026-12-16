#!/usr/bin/env bash
# AI Agent Stack 一键安装入口
#
# 用法：
#   ./bootstrap.sh --full --yes        # 新机全量安装（含 GUI）
#   ./bootstrap.sh --yes               # 只装 CLI + 配置
#   ./bootstrap.sh --config-only --yes # 只同步配置 / Skills / MCP
#   ./bootstrap.sh --dry-run           # 预览，不改系统
#   ./bootstrap.sh --verify-only       # 只跑验证
#   ./bootstrap.sh --uninstall         # 卸载配置（保留备份）
#
# 自测友好：AI_STACK_TARGET_HOME=/tmp/home ./bootstrap.sh --config-only --yes

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=lib/preflight.sh
source "$SCRIPT_DIR/lib/preflight.sh"

WITH_GUI="${WITH_GUI:-0}"
WITH_TERMINAL="${WITH_TERMINAL:-0}"
PROFILE="${PROFILE:-team}"
VERIFY_ONLY="${VERIFY_ONLY:-0}"
UNINSTALL="${UNINSTALL:-0}"
FORCE="${FORCE:-0}"
UPGRADE="${UPGRADE:-0}"

usage() {
  cat <<'EOF'
AI Agent Stack · 一键把新 Mac 变成 AI 开发机

用法：
  ./bootstrap.sh [选项]

选项：
  --full            安装 GUI 应用（Magpie / Orca / ego lite / Cua Driver）
  --with-gui        同 --full
  --with-terminal   安装终端环境（terminal-setup：Zsh / Starship / eza / bat / fzf 等）
  --no-terminal     明确跳过终端环境（默认）
  --config-only     只部署配置，不安装 Homebrew / CLI / GUI
  --dry-run         只打印将执行的操作，不修改系统
  --yes, -y         非交互模式（CI / 远程安装）
  --verify-only     只运行验证
  --uninstall       卸载配置（移动到备份目录，不删除原文件）
  --force           覆盖已有配置 / 软链（仍会先备份）
  --upgrade         已安装 OpenCode 时也重新执行安装脚本
  --no-verify       安装后不自动验证
  --profile <name>  team（默认，CLI + 配置）或 full（含 GUI）
  -h, --help        显示本帮助

示例：
  ./bootstrap.sh --dry-run
  ./bootstrap.sh --full --with-terminal --yes
  ./bootstrap.sh --with-terminal --yes
  ./bootstrap.sh --config-only --yes
  AI_STACK_TARGET_HOME=/tmp/ai-stack-test ./bootstrap.sh --config-only --yes
EOF
}

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --full|--with-gui)
        WITH_GUI=1; PROFILE="full"; shift ;;
      --with-terminal)
        WITH_TERMINAL=1; shift ;;
      --no-terminal)
        WITH_TERMINAL=0; shift ;;
      --config-only)
        CONFIG_ONLY=1; shift ;;
      --dry-run)
        DRY_RUN=1; shift ;;
      --yes|-y)
        ASSUME_YES=1; shift ;;
      --verify-only)
        VERIFY_ONLY=1; shift ;;
      --uninstall)
        UNINSTALL=1; shift ;;
      --force)
        FORCE=1; shift ;;
      --upgrade)
        UPGRADE=1; shift ;;
      --no-verify)
        SKIP_VERIFY=1; shift ;;
      --profile)
        [ "$#" -ge 2 ] || die "--profile 需要一个值：team 或 full"
        PROFILE="$2"
        case "$PROFILE" in
          team) WITH_GUI=0 ;;
          full) WITH_GUI=1 ;;
          *) die "未知 profile：$PROFILE（可选 team / full）" ;;
        esac
        shift 2 ;;
      -h|--help)
        usage; exit 0 ;;
      *)
        die "未知参数：$1（用 --help 查看）" ;;
    esac
  done
  export DRY_RUN ASSUME_YES CONFIG_ONLY WITH_GUI WITH_TERMINAL SKIP_VERIFY PROFILE FORCE UPGRADE
}

banner() {
  cat <<'EOF'
   ___    ____     _                    _____ __             __
  / _ |  /  _/    | | ___  __ _  ___   / ___// /_____ ______/ /__
 / __ | _/ /      | |/ _ \/ _` |/ _ \  \__ \/ __/ __ `/ ___/ //_/
/_/ |_|/___/      |_|\___/\__, |\___/ /____/\__/\__,_/_/  /_/   \_\  (V2)
                           /_/
EOF
  dim "OpenCode V2 + Orca + Magpie + Skills + MCP"
  dim "仓库：$REPO_ROOT"
}

main() {
  parse_args "$@"

  if [ "$VERIFY_ONLY" = "1" ]; then
    exec "$REPO_ROOT/verify.sh"
  fi
  if [ "$UNINSTALL" = "1" ]; then
    exec "$REPO_ROOT/uninstall.sh"
  fi

  # 让本次安装新增的二进制立刻可用（不依赖新开终端）
  export PATH="$TARGET_HOME/.local/bin:$TARGET_HOME/.opencode/bin:$PATH"

  banner
  print_install_plan

  if [ "$CONFIG_ONLY" != "1" ]; then
    preflight_checks
    # shellcheck source=lib/base.sh
    source "$REPO_ROOT/lib/base.sh"
    ensure_homebrew
    install_base_packages
    install_node
    # shellcheck source=lib/tools.sh
    source "$REPO_ROOT/lib/tools.sh"
    install_tools
  else
    warn "config-only：跳过系统与 CLI 安装"
  fi

  # 终端层必须在配置层之前：terminal-setup 会重写 ~/.zshrc，随后再由
  # ai-agent-stack 追加自己的集成块，避免把 AI 别名覆盖掉。
  # shellcheck source=lib/terminal.sh
  source "$REPO_ROOT/lib/terminal.sh"
  install_terminal_stack

  # shellcheck source=lib/config.sh
  source "$REPO_ROOT/lib/config.sh"
  deploy_config

  if [ "$SKIP_VERIFY" != "1" ] && [ "$DRY_RUN" != "1" ]; then
    step "验证安装"
    if [ "$CONFIG_ONLY" = "1" ]; then
      "$REPO_ROOT/verify.sh" --static || warn "验证有失败项；按上面的提示修复后重跑 ./verify.sh --static"
    else
      "$REPO_ROOT/verify.sh" || warn "验证有失败项；按上面的提示修复后重跑 ./verify.sh"
    fi
  fi

  print_next_steps

  printf '\n%s\n' "${GREEN}${BOLD}完成。${NC} 新开终端或执行：source ~/.zshrc，然后运行 opencode"
}

main "$@"
