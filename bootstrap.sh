#!/usr/bin/env bash
# AI Workstation · 统一安装入口
#
# 把四层能力按顺序装好：
#   1. 控制台：terminal-setup（Zsh / Starship / eza / bat / fzf ...）
#   2. Agent 运行时：ai-agent-stack（OpenCode V2 + 规则 + Skills + 子代理 + MCP）
#   3. 工程增强：ECC 精选（Skills / Agents / Commands / AgentShield）+ Ponytail
#   4. 业务工作流：reqflow（需求 → 方案 → TDD → 验收 → 发布 → 结项）
#
# 用法：
#   ./bootstrap.sh --dry-run                 # 预览
#   ./bootstrap.sh --yes                     # 全量（GUI + 终端 + 配置 + 工作流）
#   ./bootstrap.sh --no-gui --yes            # 不装 Magpie / Orca 等 GUI
#   ./bootstrap.sh --config-only --yes       # 只同步配置，不装任何软件
#   ./bootstrap.sh --terminal-only --yes     # 只装终端环境
#   ./bootstrap.sh --stack-only --yes        # 只装 AI Agent Stack + 工程增强
#   ./bootstrap.sh --integrations-only --yes # 只装 ECC 精选 + Ponytail
#   ./bootstrap.sh --workflow-only --yes     # 只接 reqflow 工作流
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
  --workflow-only     只接入 reqflow 业务需求工作流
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
  ./bootstrap.sh --workflow-only --yes
  AI_WORKSTATION_TARGET_HOME=/tmp/ws ./bootstrap.sh --config-only --yes
EOF
}

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --terminal-only) MODE="terminal"; shift ;;
      --stack-only)    MODE="stack"; shift ;;
      --integrations-only|--enhance-only) MODE="integrations"; shift ;;
      --workflow-only) MODE="workflow"; shift ;;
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
      --dry-run)       DRY_RUN=1; shift ;;
      --yes|-y)        ASSUME_YES=1; shift ;;
      --no-verify)     NO_VERIFY=1; shift ;;
      -h|--help)       usage; exit 0 ;;
      *) die "未知参数：$1（用 --help 查看）" ;;
    esac
  done
  export DRY_RUN ASSUME_YES NO_VERIFY MODE STACK_FULL STACK_CONFIG_ONLY WITH_TERMINAL WITH_ECC WITH_PONYTAIL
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
    workflow) needed=(reqflow) ;;
    all)      needed=(terminal-setup ai-agent-stack reqflow) ;;
    *)        return 0 ;;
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
      reqflow)        [ -f "$ROOT/modules/reqflow/bin/reqflow.mjs" ] || missing=1 ;;
      ECC)            [ -d "$ROOT/modules/ECC/skills" ] || missing=1 ;;
      ponytail)       [ -d "$ROOT/modules/ponytail/.opencode/plugins" ] || missing=1 ;;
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

install_workflow() {
  step "业务工作流：reqflow"
  if [ ! -f "$ROOT/modules/reqflow/bin/reqflow.mjs" ]; then
    if [ "$DRY_RUN" = "1" ]; then
      dim "[dry-run] 内置模块缺失：modules/reqflow"
      return 0
    fi
    die "缺少内置模块 modules/reqflow；请重新克隆仓库"
  fi

  local skill_root="$TARGET_HOME/.config/opencode/skills"
  local bin_dir="$TARGET_HOME/.local/bin"
  local stages=(00-intake 01-clarify 02-plan 03-execute 04-collaborate 05-verify 06-release 07-closeout)

  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] symlink reqflow -> $bin_dir/reqflow"
    dim "[dry-run] install reqflow bridge skill -> $skill_root/reqflow/SKILL.md"
    dim "[dry-run] symlink reqflow stage skills -> $skill_root/reqflow-*"
    dim "[dry-run] write workflow.zsh + .zshrc block"
    return 0
  fi

  mkdir -p "$bin_dir" "$skill_root"
  link_path "$ROOT/modules/reqflow/bin/reqflow.mjs" "$bin_dir/reqflow"
  ok "reqflow CLI: $bin_dir/reqflow"

  install_file "$ROOT/payload/skills/reqflow/SKILL.md" "$skill_root/reqflow/SKILL.md" 644
  local stage id
  for stage in "${stages[@]}"; do
    id="reqflow-${stage#*-}"
    link_path "$ROOT/modules/reqflow/skills/$stage" "$skill_root/$id"
  done
  ok "reqflow Skills: 1 个桥接 + 8 个阶段"

  local zsh_file="$TARGET_HOME/.config/ai-workstation/workflow.zsh"
  if [ "$DRY_RUN" != "1" ]; then
    mkdir -p "$(dirname "$zsh_file")"
    cat > "$zsh_file" <<EOF
# AI Workstation · 工作流集成（由 bootstrap.sh 生成）
export AI_WORKSTATION_HOME="$ROOT"
case ":\$PATH:" in
  *":\$HOME/.local/bin:"*) ;;
  *) export PATH="\$HOME/.local/bin:\$PATH" ;;
esac
alias rf='reqflow'
EOF
  fi
  write_block "$TARGET_HOME/.zshrc" \
    "# >>> ai-workstation >>>" \
    "# <<< ai-workstation <<<" \
    '[ -f "$HOME/.config/ai-workstation/workflow.zsh" ] && . "$HOME/.config/ai-workstation/workflow.zsh"'
  ok "工作流 shell 集成完成"
}

print_next() {
  step "下一步"
  cat <<EOF
1. 让配置生效：
   source "$TARGET_HOME/.zshrc"    # 或新开终端

2. 填个人偏好（不会提交）：
   $TARGET_HOME/.config/opencode/AGENTS.local.md

3. 启动 OpenCode：
   opencode

4. 工程增强：
   /ecc-plan  /ecc-tdd  /ecc-review  /ecc-verify
   /ponytail  /ponytail-review  /ponytail-audit

5. 跑一次工作流：
   cd <你的项目>
   reqflow init demo --dir ./requirements --hooks
   cd ./requirements/demo && reqflow status

6. 健康检查：
   "$ROOT/verify.sh"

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
    dim "终端 + OpenCode V2 + Orca + Magpie + ECC + Ponytail + reqflow"
  }

  banner
  print_plan

  if [ "$MODE" = "all" ] || [ "$MODE" = "terminal" ] || [ "$MODE" = "stack" ] \
     || [ "$MODE" = "integrations" ] || [ "$MODE" = "workflow" ]; then
    ensure_modules
  fi

  # shellcheck source=lib/integrations.sh
  source "$ROOT/lib/integrations.sh"

  case "$MODE" in
    all)
      install_terminal
      install_stack
      install_integrations
      install_workflow
      ;;
    terminal) install_terminal ;;
    stack)
      install_stack
      install_integrations
      ;;
    integrations) install_integrations ;;
    workflow) install_workflow ;;
    *) die "未知模式：$MODE" ;;
  esac

  if [ "$NO_VERIFY" != "1" ] && [ "$DRY_RUN" != "1" ]; then
    step "验证"
    local verify_args=()
    case "$MODE" in
      terminal) verify_args=(--terminal-only) ;;
      stack)    verify_args=(--stack-only) ;;
      integrations) verify_args=(--integrations-only) ;;
      workflow) verify_args=(--workflow-only) ;;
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
