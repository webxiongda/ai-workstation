#!/usr/bin/env bash
# AI Workstation 健康检查
#
# 用法：
#   ./verify.sh                  # 检查全部三层
#   ./verify.sh --static         # 跳过 CLI / GUI / 服务检查
#   ./verify.sh --terminal-only      # 只查控制台
#   ./verify.sh --stack-only         # 只查 Agent 运行时 + 工程增强
#   ./verify.sh --integrations-only  # 只查 ECC / Ponytail
#   ./verify.sh --workflow-only      # 只查 reqflow
#   ./verify.sh --deep               # 额外跑 ai-agent-stack 的深度检查

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_HOME="${AI_WORKSTATION_TARGET_HOME:-$HOME}"
MODE="all"
STATIC=0
DEEP=0

for arg in "$@"; do
  case "$arg" in
    --static) STATIC=1 ;;
    --deep) DEEP=1 ;;
    --terminal-only) MODE="terminal" ;;
    --stack-only) MODE="stack" ;;
    --integrations-only|--enhance-only) MODE="integrations" ;;
    --workflow-only) MODE="workflow" ;;
    -h|--help)
      sed -n '2,12p' "$0" | sed 's/^# //'
      exit 0 ;;
    *) echo "未知参数：$arg" >&2; exit 2 ;;
  esac
done

BOLD=$'\033[1m'
DIM=$'\033[2m'
RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
BLUE=$'\033[34m'
NC=$'\033[0m'

TMP_FILE="$(mktemp)"
trap 'rm -f "$TMP_FILE"' EXIT

PASS=0
WARN=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf '%s\n' "${GREEN}✓${NC} $*"; }
warn_check() { WARN=$((WARN + 1)); printf '%s\n' "${YELLOW}!${NC} $*"; }
fail_check() { FAIL=$((FAIL + 1)); printf '%s\n' "${RED}✗${NC} $*"; }
info() { printf '%s\n' "${BLUE}==>${NC} $*"; }
have() { command -v "$1" >/dev/null 2>&1; }

echo "${BOLD}AI Workstation 验证${NC}"
echo "目标 HOME: $TARGET_HOME"
echo "模式: $MODE$([ "$STATIC" = "1" ] && echo " / static" || true)$([ "$DEEP" = "1" ] && echo " / deep" || true)"
echo

# ---------- 模块 ----------
info "模块"
needed=()
case "$MODE" in
  terminal) needed=(terminal-setup) ;;
  stack)    needed=(ai-agent-stack ECC ponytail) ;;
  integrations) needed=(ECC ponytail) ;;
  workflow) needed=(reqflow) ;;
  all)      needed=(terminal-setup ai-agent-stack ECC ponytail reqflow) ;;
esac
for m in "${needed[@]}"; do
  if [ -d "$ROOT/modules/$m" ] && [ -n "$(ls -A "$ROOT/modules/$m" 2>/dev/null)" ]; then
    pass "模块存在: modules/$m"
  else
    fail_check "内置模块缺失: modules/$m（仓库不完整，请重新克隆）"
  fi
done

# ---------- 控制台 ----------
if [ "$MODE" = "all" ] || [ "$MODE" = "terminal" ]; then
  info "控制台（terminal-setup）"
  missing=""
  for cmd in zsh starship eza bat fd rg fzf zoxide lazygit delta; do
    have "$cmd" || missing="$missing $cmd"
  done
  if [ -z "$missing" ]; then
    pass "终端工具齐全"
  else
    warn_check "终端工具未安装：$missing（可选；./bootstrap.sh --terminal-only）"
  fi
  if [ -f "$TARGET_HOME/.config/starship.toml" ]; then
    pass "Starship 配置存在"
  else
    warn_check "缺少 ~/.config/starship.toml（可选）"
  fi
  if [ -f "$TARGET_HOME/.zshrc" ] && grep -qF "starship init zsh" "$TARGET_HOME/.zshrc" 2>/dev/null; then
    pass ".zshrc 已接入 Starship"
  else
    warn_check ".zshrc 未接入 Starship（可选）"
  fi
fi

# ---------- Agent 运行时 ----------
if [ "$MODE" = "all" ] || [ "$MODE" = "stack" ]; then
  info "Agent 运行时（ai-agent-stack）"
  if [ -f "$ROOT/modules/ai-agent-stack/verify.sh" ]; then
    stack_args=(--static)
    [ "$DEEP" = "1" ] && stack_args=(--deep)
    if AI_STACK_TARGET_HOME="$TARGET_HOME" bash "$ROOT/modules/ai-agent-stack/verify.sh" "${stack_args[@]}" >"$TMP_FILE" 2>&1; then
      pass "ai-agent-stack 验证通过"
      tail -1 "$TMP_FILE" | sed 's/^/    /'
    else
      fail_check "ai-agent-stack 验证失败（详见下方）"
      tail -20 "$TMP_FILE" | sed 's/^/    /'
    fi
  else
    fail_check "缺少 modules/ai-agent-stack/verify.sh"
  fi

  if [ "$STATIC" != "1" ]; then
    have opencode && pass "opencode: $(command -v opencode)" || fail_check "opencode 未安装"
    have orca && pass "orca: $(command -v orca)" || warn_check "orca 未安装（可选）"
    [ -d "/Applications/magpie.app" ] && pass "Magpie 已安装" || warn_check "Magpie 未安装（可选）"
    [ -d "/Applications/ego lite.app" ] && pass "ego lite 已安装" || warn_check "ego lite 未安装（可选；浏览器自动化）"
    have cua-driver && pass "cua-driver: $(command -v cua-driver)" || warn_check "cua-driver 未安装（可选；桌面 GUI）"
    have lark-cli && pass "lark-cli: $(command -v lark-cli)" || warn_check "lark-cli 未安装（飞书 Skills 不可用）"
    if curl -fsS --max-time 3 http://127.0.0.1:3425/v1/models >/dev/null 2>&1; then
      pass "Magpie 网关可访问"
    else
      warn_check "Magpie 网关不可访问（打开 Magpie 并登录）"
    fi
  fi
fi

# ---------- 工程增强 ----------
if [ "$MODE" = "all" ] || [ "$MODE" = "stack" ] || [ "$MODE" = "integrations" ]; then
  info "工程增强（ECC 精选 + Ponytail）"
  OC="$TARGET_HOME/.config/opencode"
  required=0
  [ "$MODE" = "integrations" ] && required=1

  integration_issue() {
    if [ "$required" = "1" ]; then
      fail_check "$*"
    else
      warn_check "$*"
    fi
  }

  if [ -f "$OC/AGENTS.ecc.md" ]; then
    pass "ECC 工程纪律文件存在"
  else
    integration_issue "ECC 未安装（./bootstrap.sh --integrations-only）"
  fi

  skill_count="$(find "$OC/skills" -maxdepth 1 -type l -name 'ecc-*' 2>/dev/null | wc -l | tr -d ' ')"
  agent_count="$(find "$OC/agents" -maxdepth 1 -name 'ecc-*.md' 2>/dev/null | wc -l | tr -d ' ')"
  command_count="$(find "$OC/commands" -maxdepth 1 -name 'ecc-*.md' 2>/dev/null | wc -l | tr -d ' ')"
  if [ "${skill_count:-0}" -ge 12 ] 2>/dev/null; then
    pass "ECC Skills: $skill_count 个"
  else
    integration_issue "ECC Skills 不足：${skill_count:-0}（期望 12）"
  fi
  if [ "${agent_count:-0}" -ge 10 ] 2>/dev/null; then
    pass "ECC Agents: $agent_count 个"
  else
    integration_issue "ECC Agents 不足：${agent_count:-0}（期望 10）"
  fi
  if [ "${command_count:-0}" -ge 10 ] 2>/dev/null; then
    pass "ECC Commands: $command_count 个"
  else
    integration_issue "ECC Commands 不足：${command_count:-0}（期望 10）"
  fi

  if grep -qF -- "AGENTS.ecc.md" "$OC/opencode.json" 2>/dev/null; then
    pass "opencode.json 已加载 ECC 纪律"
  else
    integration_issue "opencode.json 未加载 AGENTS.ecc.md"
  fi

  if grep -qF -- "modules/ponytail/.opencode/plugins" "$OC/opencode.json" 2>/dev/null; then
    pass "Ponytail 插件已注册"
  else
    integration_issue "Ponytail 插件未注册"
  fi

  if [ -x "$TARGET_HOME/.local/bin/ecc-security-scan" ]; then
    pass "AgentShield 包装脚本: ecc-security-scan"
  else
    integration_issue "缺少 ecc-security-scan"
  fi

  if [ -f "$TARGET_HOME/.config/ai-workstation/integrations.json" ]; then
    pass "工程增强状态文件存在"
  else
    integration_issue "缺少工程增强状态文件（重新运行 --integrations-only）"
  fi
fi

# ---------- 工作流 ----------
if [ "$MODE" = "all" ] || [ "$MODE" = "workflow" ]; then
  info "业务工作流（reqflow）"
  if have node; then
    if node "$ROOT/modules/reqflow/bin/reqflow.mjs" validate >/dev/null 2>&1; then
      pass "reqflow workflow 规范校验通过"
    else
      fail_check "reqflow workflow 校验失败"
    fi
  else
    fail_check "缺少 node，无法运行 reqflow"
  fi

  if [ -x "$TARGET_HOME/.local/bin/reqflow" ]; then
    pass "reqflow CLI: $TARGET_HOME/.local/bin/reqflow"
  else
    fail_check "缺少 reqflow CLI（./bootstrap.sh --workflow-only）"
  fi

  if [ -f "$TARGET_HOME/.config/opencode/skills/reqflow/SKILL.md" ]; then
    pass "reqflow 桥接 Skill 存在"
  else
    fail_check "缺少 reqflow 桥接 Skill"
  fi

  missing_stage=""
  for stage in 00-intake 01-clarify 02-plan 03-execute 04-collaborate 05-verify 06-release 07-closeout; do
    id="reqflow-${stage#*-}"
    [ -e "$TARGET_HOME/.config/opencode/skills/$id" ] || missing_stage="$missing_stage $id"
  done
  if [ -z "$missing_stage" ]; then
    pass "8 个阶段 Skill 齐全"
  else
    fail_check "缺少阶段 Skill：$missing_stage"
  fi

  if grep -qF -- "# >>> ai-workstation >>>" "$TARGET_HOME/.zshrc" 2>/dev/null; then
    pass ".zshrc 含 ai-workstation 集成"
  else
    warn_check ".zshrc 未找到 ai-workstation 集成"
  fi
fi

# ---------- 文档与安全 ----------
info "仓库"
doc_count=0
for f in README.md docs/00-全景.md docs/08-reqflow工作流.md docs/09-组合拳.md docs/14-ECC-Ponytail-最佳方案.md; do
  if [ -f "$ROOT/$f" ]; then doc_count=$((doc_count + 1)); else fail_check "缺少文档: $f"; fi
done
[ "$doc_count" -eq 5 ] && pass "核心文档齐全"

secret_paths=("$ROOT/bootstrap.sh" "$ROOT/verify.sh" "$ROOT/README.md" "$ROOT/AGENTS.md" \
  "$ROOT/PLAN.md" "$ROOT/CONTRIBUTING.md" "$ROOT/docs" "$ROOT/scripts" "$ROOT/payload" "$ROOT/lib")
if [ -f "$ROOT/scripts/check-secrets.sh" ] && bash "$ROOT/scripts/check-secrets.sh" "${secret_paths[@]}" >/dev/null 2>&1; then
  pass "仓库未发现常见明文凭据"
else
  fail_check "仓库疑似包含凭据，运行 scripts/check-secrets.sh"
fi

echo
printf '%s\n' "${BOLD}结果：${GREEN}PASS $PASS${NC}  ${YELLOW}WARN $WARN${NC}  ${RED}FAIL $FAIL${NC}"
if [ "$FAIL" -gt 0 ]; then
  echo "${RED}有失败项，请按上面提示修复。${NC}"
  exit 1
fi
echo "${GREEN}检查通过。${NC}"
