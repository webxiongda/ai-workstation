#!/usr/bin/env bash
# AI Workstation · 统一安装入口
#
# 把四层能力按顺序装好：
#   1. 软件：Magpie / Orca / ego lite / Cua Driver 与本机应用清单
#   2. 控制台：terminal-setup（Zsh / Starship / eza / bat / fzf ...）
#   3. Agent 运行时：ai-agent-stack（OpenCode V2 + 规则 + Skills + 子代理 + MCP）
#   4. 个人配置：mac-setup（软件清单 + dotfiles）+ ai-profile（规则 / Skills / 子代理）
#                + ide-config（VSCode / OpenIDEA）；由 ./export.sh 从旧机器导出
#   5. 工程增强：ECC 精选（Skills / Agents / Commands / AgentShield）+ Ponytail
#
# 用法：
#   ./bootstrap.sh --dry-run                 # 预览
#   ./bootstrap.sh --yes                     # 全量（软件 + 终端 + 配置 + 工程增强）
#   ./bootstrap.sh --no-gui --yes            # 不装 Magpie / Orca 等 GUI
#   ./bootstrap.sh --config-only --yes       # 只同步配置，不装任何软件
#   ./bootstrap.sh --terminal-only --yes     # 只装终端环境
#   ./bootstrap.sh --stack-only --yes        # 只装 AI Agent Stack + 工程增强
#   ./bootstrap.sh --integrations-only --yes # 只装 ECC 精选 + Ponytail
#   ./bootstrap.sh --personal-only --yes     # 只导入个人配置（软件清单 / dotfiles / AI 配置 / IDE）
#   ./bootstrap.sh --yes --no-personal       # 只装通用工作台，不导入个人配置
#   ./bootstrap.sh --verify-only             # 只跑验证

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_HOME="${AI_WORKSTATION_TARGET_HOME:-$HOME}"
STATE_HOME="${AI_WORKSTATION_STATE_HOME:-$TARGET_HOME/.ai-workstation}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$STATE_HOME/backups/$STAMP"

DRY_RUN="${DRY_RUN:-0}"
ASSUME_YES="${ASSUME_YES:-0}"
NO_VERIFY="${NO_VERIFY:-0}"
MODE="${MODE:-all}"
STACK_FULL="${STACK_FULL:-1}"
STACK_CONFIG_ONLY="${STACK_CONFIG_ONLY:-0}"
WITH_TERMINAL="${WITH_TERMINAL:-1}"
WITH_ECC="${WITH_ECC:-1}"
WITH_PONYTAIL="${WITH_PONYTAIL:-1}"
WITH_PERSONAL="${WITH_PERSONAL:-1}"
WITH_IDE="${WITH_IDE:-1}"

BOLD=$'\033[1m'
DIM=$'\033[2m'
RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
BLUE=$'\033[34m'
CYAN=$'\033[36m'
NC=$'\033[0m'

info() { printf '%s\n' "${BLUE}==>${NC} $*"; }
ok()   { printf '%s\n' "${GREEN}✓${NC} $*"; }
warn() { printf '%s\n' "${YELLOW}!${NC} $*" >&2; }
err()  { printf '%s\n' "${RED}✗${NC} $*" >&2; }
dim()  { printf '%s\n' "${DIM}$*${NC}"; }
step() { printf '\n%s\n' "${BOLD}${CYAN}━━ $* ━━${NC}"; }
die()  { err "$*"; exit 1; }

have() { command -v "$1" >/dev/null 2>&1; }

run() {
  if [ "$DRY_RUN" = "1" ]; then
    printf '%s\n' "${DIM}[dry-run] $*${NC}"
    return 0
  fi
  "$@"
}

confirm() {
  local prompt="${1:-继续?}"
  if [ "$ASSUME_YES" = "1" ]; then return 0; fi
  if [ ! -t 0 ]; then
    warn "非交互环境，跳过需要确认的操作：$prompt（加 --yes 可自动确认）"
    return 1
  fi
  local answer=""
  printf '%s [y/N] ' "$prompt"
  read -r answer
  case "$answer" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}

backup_path() {
  local src="$1"
  [ -e "$src" ] || [ -L "$src" ] || return 0
  local rel="${src#$TARGET_HOME/}"
  rel="${rel#/}"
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

install_file() {
  local src="$1" dst="$2" mode="${3:-644}"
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
    backup_path "$dst"
  fi
  cp "$src" "$dst"
  chmod "$mode" "$dst" 2>/dev/null || true
}

link_path() {
  local target="$1" link="$2"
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
    backup_path "$link"
    if [ -d "$link" ] && [ ! -L "$link" ]; then
      rm -rf "$link"
    else
      rm -f "$link"
    fi
  fi
  ln -s "$target" "$link"
}

write_block() {
  local file="$1" start="$2" end="$3" content="$4"
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] write block $start in $file"
    return 0
  fi
  mkdir -p "$(dirname "$file")"
  touch "$file"
  if grep -qF -- "$start" "$file"; then
    dim "代码块已存在: $file"
    return 0
  fi
  backup_path "$file"
  {
    printf '\n%s\n' "$start"
    printf '%s\n' "$content"
    printf '%s\n' "$end"
  } >> "$file"
}

usage() {
  cat <<'EOF'
AI Workstation · 从终端到多智能体的完整工作台

用法：
  ./bootstrap.sh [选项]

模式（默认 all）：
  --terminal-only     只安装终端环境（terminal-setup）
  --stack-only        只安装 AI Agent Stack + 工程增强
  --integrations-only 只安装 ECC 精选 + Ponytail
  --personal-only     只导入个人配置（软件清单 + dotfiles + AI 配置 + IDE）
  --verify-only       只运行验证

安装范围：
  --full              安装 GUI（Magpie / Orca / ego lite / Cua Driver），默认开启
  --no-gui            不安装 GUI，只装 CLI + 配置
  --config-only       只部署配置，不安装任何软件
  --no-terminal       不安装 / 不修改终端环境
  --with-terminal     强制安装终端环境（--config-only 时也可用）
  --no-ecc            跳过 ECC 精选
  --with-ecc          安装 ECC 精选（默认开启）
  --no-ponytail       跳过 Ponytail 插件
  --with-ponytail     安装 Ponytail 插件（默认开启）
  --no-personal       不导入个人配置（modules/mac-setup / ai-profile / ide-config）
  --no-ide            不导入 IDE 配置（modules/ide-config）

通用：
  --dry-run           只打印将执行的操作，不修改系统
  --yes, -y           非交互模式
  --no-verify         安装后不自动验证
  -h, --help          显示本帮助

示例：
  ./bootstrap.sh --dry-run
  ./bootstrap.sh --yes
  ./bootstrap.sh --no-gui --yes
  ./bootstrap.sh --config-only --yes
  ./bootstrap.sh --terminal-only --yes
  ./bootstrap.sh --integrations-only --yes
  ./bootstrap.sh --personal-only --config-only --yes   # 只还原配置，不装软件
  AI_WORKSTATION_TARGET_HOME=/tmp/ws ./bootstrap.sh --config-only --yes
EOF
}

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --terminal-only) MODE="terminal"; shift ;;
      --stack-only)    MODE="stack"; shift ;;
      --integrations-only|--enhance-only) MODE="integrations"; shift ;;
      --personal-only) MODE="personal"; WITH_PERSONAL=1; shift ;;
      --verify-only)   MODE="verify"; shift ;;
      --full)          STACK_FULL=1; shift ;;
      --no-gui)        STACK_FULL=0; shift ;;
      --config-only)   STACK_CONFIG_ONLY=1; STACK_FULL=0; WITH_TERMINAL=0; shift ;;
      --no-terminal)   WITH_TERMINAL=0; shift ;;
      --with-terminal) WITH_TERMINAL=1; shift ;;
      --no-ecc)        WITH_ECC=0; shift ;;
      --with-ecc)      WITH_ECC=1; shift ;;
      --no-ponytail)   WITH_PONYTAIL=0; shift ;;
      --with-ponytail) WITH_PONYTAIL=1; shift ;;
      --no-personal)   WITH_PERSONAL=0; shift ;;
      --no-ide)        WITH_IDE=0; shift ;;
      --dry-run)       DRY_RUN=1; shift ;;
      --yes|-y)        ASSUME_YES=1; shift ;;
      --no-verify)     NO_VERIFY=1; shift ;;
      -h|--help)       usage; exit 0 ;;
      *) die "未知参数：$1（用 --help 查看）" ;;
    esac
  done
  if [ "$MODE" = "personal" ] && [ "$WITH_PERSONAL" = "0" ]; then
    die "--personal-only 与 --no-personal 不能同时使用"
  fi
  export DRY_RUN ASSUME_YES NO_VERIFY MODE STACK_FULL STACK_CONFIG_ONLY WITH_TERMINAL WITH_ECC WITH_PONYTAIL \
    WITH_PERSONAL WITH_IDE
}

print_plan() {
  step "安装计划"
  cat <<EOF
  mode          : ${MODE}
  target home   : ${TARGET_HOME}
  with-terminal : ${WITH_TERMINAL}
  with-gui      : ${STACK_FULL}
  with-ecc      : ${WITH_ECC}
  with-ponytail : ${WITH_PONYTAIL}
  with-personal : ${WITH_PERSONAL}
  with-ide      : ${WITH_IDE}
  config-only   : ${STACK_CONFIG_ONLY}
  backups       : ${BACKUP_DIR}
  modules       : ${ROOT}/modules
EOF
  if [ "$DRY_RUN" = "1" ]; then warn "dry-run：只打印，不写入"; fi
}

ensure_modules() {
  local needed=() m
  case "$MODE" in
    terminal) needed=(terminal-setup) ;;
    stack)    needed=(ai-agent-stack) ;;
    integrations) needed=() ;;
    personal) needed=() ;;
    all)      needed=(terminal-setup ai-agent-stack) ;;
    *)        return 0 ;;
  esac

  case "$MODE" in
    all|personal)
      if [ "${WITH_PERSONAL:-1}" = "1" ]; then
        needed+=(mac-setup ai-profile)
        [ "${WITH_IDE:-1}" = "1" ] && needed+=(ide-config)
      fi
      ;;
  esac

  case "$MODE" in
    all|stack|integrations)
      [ "${WITH_ECC:-1}" = "1" ] && needed+=(ECC)
      [ "${WITH_PONYTAIL:-1}" = "1" ] && needed+=(ponytail)
      ;;
  esac

  if [ "${#needed[@]}" -eq 0 ]; then
    return 0
  fi

  local missing=0
  for m in "${needed[@]}"; do
    case "$m" in
      terminal-setup) [ -f "$ROOT/modules/terminal-setup/setup.sh" ] || missing=1 ;;
      ai-agent-stack) [ -f "$ROOT/modules/ai-agent-stack/bootstrap.sh" ] || missing=1 ;;
      ECC)            [ -d "$ROOT/modules/ECC/skills" ] || missing=1 ;;
      ponytail)       [ -d "$ROOT/modules/ponytail/.opencode/plugins" ] || missing=1 ;;
      mac-setup)      [ -f "$ROOT/modules/mac-setup/scripts/install.sh" ] || missing=1 ;;
      ai-profile)     [ -f "$ROOT/modules/ai-profile/opencode/AGENTS.md" ] || missing=1 ;;
      ide-config)     [ -f "$ROOT/modules/ide-config/scripts/install.sh" ] || missing=1 ;;
    esac
  done
  [ "$missing" = "0" ] && return 0
  die "内置模块缺失：${needed[*]}；请重新克隆仓库（本版本不使用 submodule）"
}

install_terminal() {
  [ "$WITH_TERMINAL" = "1" ] || { dim "未启用终端层"; return 0; }
  step "控制台：terminal-setup"
  if [ ! -f "$ROOT/modules/terminal-setup/setup.sh" ]; then
    if [ "$DRY_RUN" = "1" ]; then
      dim "[dry-run] 内置模块缺失：modules/terminal-setup"
      return 0
    fi
    die "缺少内置模块 modules/terminal-setup；请重新克隆仓库"
  fi

  if [ "$DRY_RUN" = "1" ]; then
    bash "$ROOT/modules/terminal-setup/setup.sh" --dry-run --skip-node </dev/null \
      || warn "terminal-setup dry-run 返回非 0（不影响后续）"
    return 0
  fi

  # --skip-node：Node 由 ai-agent-stack 的 base 层统一安装。
  # </dev/null：可选工具（Zellij / Yazi）在无人值守时默认跳过。
  if bash "$ROOT/modules/terminal-setup/setup.sh" --skip-node </dev/null; then
    ok "终端环境完成"
  else
    warn "terminal-setup 未完全成功；恢复 ~/.zshrc.bak.* 不影响 AI 配置"
  fi
}

install_stack() {
  step "Agent 运行时：ai-agent-stack"
  if [ ! -f "$ROOT/modules/ai-agent-stack/bootstrap.sh" ]; then
    if [ "$DRY_RUN" = "1" ]; then
      dim "[dry-run] 内置模块缺失：modules/ai-agent-stack"
      return 0
    fi
    die "缺少内置模块 modules/ai-agent-stack；请重新克隆仓库"
  fi

  # 非 macOS 的完整安装由 ai-agent-stack 拒绝；dry-run 只展示配置层即可。
  if [ "$DRY_RUN" = "1" ] && [ "$(uname -s)" != "Darwin" ]; then
    dim "[dry-run] 非 macOS：跳过 ai-agent-stack 完整安装预检"
    return 0
  fi

  local args=(--no-terminal)
  [ "$STACK_FULL" = "1" ] && args+=(--full)
  [ "$STACK_CONFIG_ONLY" = "1" ] && args+=(--config-only)
  [ "$DRY_RUN" = "1" ] && args+=(--dry-run)
  [ "$ASSUME_YES" = "1" ] && args+=(--yes)
  [ "$NO_VERIFY" = "1" ] && args+=(--no-verify)

  # 必须把目标 HOME 传给 ai-agent-stack；否则 --config-only 测试会写到真实 HOME。
  AI_STACK_TARGET_HOME="$TARGET_HOME" \
  AI_STACK_HOME="$TARGET_HOME/.ai-agent-stack" \
    bash "$ROOT/modules/ai-agent-stack/bootstrap.sh" "${args[@]}"
}

install_personal() {
  [ "$WITH_PERSONAL" = "1" ] || { dim "未启用个人配置层（--no-personal）"; return 0; }
  local is_mac=0
  [ "$(uname -s)" = "Darwin" ] && is_mac=1

  # 1) 软件清单 + 全局工具 + dotfiles
  step "个人配置：软件清单 + dotfiles（mac-setup）"
  local ms_args=()
  [ "$DRY_RUN" = "1" ] && ms_args+=(--dry-run)
  if [ "$STACK_CONFIG_ONLY" = "1" ] || [ "$is_mac" = "0" ]; then
    ms_args+=(--no-brew --no-tools)
  elif [ "$STACK_FULL" = "0" ]; then
    ms_args+=(--no-casks)
  fi
  if MAC_SETUP_HOME="$TARGET_HOME" MAC_SETUP_BACKUP_DIR="$BACKUP_DIR/mac-setup" \
      bash "$ROOT/modules/mac-setup/scripts/install.sh" ${ms_args[@]+"${ms_args[@]}"}; then
    ok "软件清单 + dotfiles 完成"
  else
    warn "mac-setup 有未成功的项（见上方列表）；其余层不受影响"
  fi

  # 2) 个人 AI 配置：放在 ai-agent-stack 之后，个人规则 / Skills 覆盖团队默认版
  step "个人配置：规则 / Skills / 子代理（ai-profile）"
  have python3 || die "缺少 python3，无法导入个人 AI 配置"
  local ap_args=(--backup-dir "$BACKUP_DIR/ai-profile")
  [ "$DRY_RUN" = "1" ] && ap_args+=(--dry-run)
  if AI_PROFILE_HOME="$TARGET_HOME" python3 "$ROOT/modules/ai-profile/scripts/profile.py" install "${ap_args[@]}"; then
    ok "个人 AI 配置完成"
  else
    warn "ai-profile 导入失败；OpenCode 仍使用 ai-agent-stack 的默认配置"
  fi

  # 3) IDE 配置
  [ "$WITH_IDE" = "1" ] || { dim "未启用 IDE 配置（--no-ide）"; return 0; }
  step "个人配置：VSCode + OpenIDEA（ide-config）"
  if [ "$is_mac" = "0" ]; then
    dim "非 macOS：跳过 IDE 配置"
    return 0
  fi
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] 导入 VSCode / OpenIDEA 配置到 $TARGET_HOME（ide-config 无 dry-run，此处只打印）"
    return 0
  fi
  local ide_args=()
  if [ "$STACK_CONFIG_ONLY" = "1" ] || [ "$TARGET_HOME" != "$HOME" ]; then
    # 只写配置：不装 App、不装扩展（临时 HOME 测试时也不能动真实应用）
    ide_args+=(--no-apps --no-extensions)
  elif [ "$STACK_FULL" = "0" ]; then
    ide_args+=(--no-apps)
  fi
  if HOME="$TARGET_HOME" BACKUP_ROOT="$BACKUP_DIR/ide-config" \
      bash "$ROOT/modules/ide-config/scripts/install.sh" ${ide_args[@]+"${ide_args[@]}"}; then
    ok "IDE 配置完成（重启 IDE 生效）"
  else
    warn "ide-config 未完全成功；可单独重跑 ./modules/ide-config/scripts/install.sh"
  fi
}

print_next() {
  step "下一步"
  cat <<EOF
1. 让配置生效：
   source "$TARGET_HOME/.zshrc"    # 或新开终端

2. 私有值（服务器 IP、飞书 ID 等，不入库）：
   把旧机器的 ~/.config/ai-workstation/private.tsv 复制过来后重跑：
   ./bootstrap.sh --personal-only --config-only --yes

3. 启动 OpenCode：
   opencode

4. 工程增强：
   /ecc-plan  /ecc-tdd  /ecc-review  /ecc-verify
   /ponytail  /ponytail-review  /ponytail-audit

5. 跑一次完整闭环：
   /ecc-plan 接一个真实需求
   /ecc-tdd 写测试 → 实现 → 重构
   /ecc-verify 收尾验收

6. 健康检查：
   "$ROOT/verify.sh"

7. 以后改了本机配置，一键备份回仓库：
   "$ROOT/export.sh" && git -C "$ROOT" push

备份目录：$BACKUP_DIR
EOF
}

main() {
  parse_args "$@"

  if [ "$MODE" = "verify" ]; then
    exec "$ROOT/verify.sh"
  fi

  banner() {
    cat <<'EOF'
    _    ___    __        __         _     __           _   __
   / \  |_ _|   \ \      / /__  _ __| | __| |_____  __ | |_/ /____ _ _ __
  / _ \  | |     \ \ /\ / / _ \| '__| |/ _` / __\ \/ / | __/ _ \| '_ \| '__|
 / ___ \ | |      \ V  V / (_) | |  | | (_| \__ \>  <  | || (_) | |_) | |
/_/   \_\___|      \_/\_/ \___/|_|  |_|\__,_|___/_/\_\  \__\___/| .__/|_|
                                                                 |_|
EOF
    dim "终端 + OpenCode V2 + Orca + Magpie + ECC + Ponytail + 个人配置"
  }

  banner
  print_plan

  if [ "$MODE" = "all" ] || [ "$MODE" = "terminal" ] || [ "$MODE" = "stack" ] \
     || [ "$MODE" = "integrations" ] || [ "$MODE" = "personal" ]; then
    ensure_modules
  fi

  # shellcheck source=lib/integrations.sh
  source "$ROOT/lib/integrations.sh"

  case "$MODE" in
    all)
      install_terminal
      install_stack
      # 个人配置先于工程增强：ECC 子代理要读取合并后的最终 model
      install_personal
      install_integrations
      ;;
    terminal) install_terminal ;;
    stack)
      install_stack
      install_integrations
      ;;
    integrations) install_integrations ;;
    personal) install_personal ;;
    *) die "未知模式：$MODE" ;;
  esac

  if [ "$NO_VERIFY" != "1" ] && [ "$DRY_RUN" != "1" ]; then
    step "验证"
    local verify_args=()
    case "$MODE" in
      terminal) verify_args=(--terminal-only) ;;
      stack)    verify_args=(--stack-only) ;;
      integrations) verify_args=(--integrations-only) ;;
      personal) verify_args=(--personal-only) ;;
    esac
    if "$ROOT/verify.sh" ${verify_args[@]+"${verify_args[@]}"}; then
      ok "验证通过"
    else
      warn "验证有失败项；按上面的提示修复后重跑 ./verify.sh"
    fi
  fi

  print_next
  printf '\n%s\n' "${GREEN}${BOLD}完成。${NC} 新开终端或执行：source ~/.zshrc"
}

main "$@"
