#!/usr/bin/env bash
# AI Workstation 健康检查
#
# 用法：
#   ./verify.sh                  # 检查全部四层
#   ./verify.sh --static         # 跳过 CLI / GUI / 服务检查
#   ./verify.sh --terminal-only      # 只查控制台
#   ./verify.sh --stack-only         # 只查 Agent 运行时 + 工程增强
#   ./verify.sh --integrations-only  # 只查 ECC / Ponytail
#   ./verify.sh --personal-only      # 只查个人配置（dotfiles / AI 配置 / 软件清单）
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
    --personal-only) MODE="personal" ;;
    -h|--help)
      sed -n '2,12p' "$0" | sed 's/^# //'
      exit 0 ;;
    *) echo "未知参数：$arg" >&2; exit 2 ;;
  esac
done

BOLD=$'\033[1m'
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
  personal) needed=(mac-setup ai-profile ide-config) ;;
  all)      needed=(terminal-setup ai-agent-stack ECC ponytail mac-setup ai-profile ide-config) ;;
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

# ---------- 个人配置 ----------
if [ "$MODE" = "all" ] || [ "$MODE" = "personal" ]; then
  info "个人配置（mac-setup / ai-profile）"
  OC="$TARGET_HOME/.config/opencode"
  personal_issue() {
    if [ "$MODE" = "personal" ]; then fail_check "$*"; else warn_check "$*"; fi
  }

  # dotfiles：和仓库快照（还原 HOME 后）逐个比较
  dot_same=0; dot_diff=""
  for rel in .zshrc .gitconfig .config/starship.toml .config/ghostty/config; do
    repo_file="$ROOT/modules/mac-setup/dotfiles/$rel"
    [ -f "$repo_file" ] || continue
    if [ -f "$TARGET_HOME/$rel" ] && sed "s#__HOME__/#$TARGET_HOME/#g" "$repo_file" | cmp -s - "$TARGET_HOME/$rel"; then
      dot_same=$((dot_same + 1))
    else
      dot_diff="$dot_diff ~/$rel"
    fi
  done
  if [ -z "$dot_diff" ]; then
    pass "dotfiles 与仓库一致（$dot_same 个）"
  else
    warn_check "dotfiles 与仓库不同：$dot_diff（改过本机就 ./export.sh；要恢复就 ./bootstrap.sh --personal-only --config-only --yes）"
  fi

  if [ ! -f "$OC/AGENTS.md" ]; then
    personal_issue "缺少全局规则 $OC/AGENTS.md"
  elif grep -q '{{PRIVATE:' "$OC/AGENTS.md" 2>/dev/null; then
    warn_check "全局规则里有未还原的私有值占位符（复制 private.tsv 到 ~/.config/ai-workstation/ 后重跑 --personal-only）"
  else
    pass "全局规则已就位，私有值已还原"
  fi

  if [ -d "$ROOT/modules/ai-profile/opencode/skills" ]; then
    total=0; missing_skills=""
    for d in "$ROOT/modules/ai-profile/opencode/skills"/*/; do
      name="$(basename "$d")"
      total=$((total + 1))
      [ -f "$OC/skills/$name/SKILL.md" ] || missing_skills="$missing_skills $name"
    done
    if [ -z "$missing_skills" ]; then
      pass "个人 Skills 齐全（$total 个）"
    else
      personal_issue "个人 Skills 缺失：$missing_skills（./bootstrap.sh --personal-only --config-only --yes）"
    fi
  fi

  if [ -f "$TARGET_HOME/.agents/tests/test_global_context.py" ]; then
    pass "全局上下文自测已就位（~/.agents/tests）"
  else
    personal_issue "缺少 ~/.agents/tests/test_global_context.py"
  fi

  if [ "$STATIC" != "1" ] && have brew && [ -f "$ROOT/modules/mac-setup/Brewfile" ]; then
    formula_file="$(mktemp)"
    grep -vE '^cask ' "$ROOT/modules/mac-setup/Brewfile" > "$formula_file" || true
    if brew bundle check --no-upgrade --file "$formula_file" >/dev/null 2>&1; then
      pass "Brewfile 的 formula 已全部安装"
    else
      warn_check "Brewfile 有未安装的 formula（./modules/mac-setup/scripts/install.sh --no-casks）"
    fi
    rm -f "$formula_file"
  fi
fi

# ---------- 文档与安全 ----------
info "仓库"
doc_count=0
for f in README.md docs/00-全景.md docs/08-工程闭环.md docs/09-组合拳.md docs/14-ECC-Ponytail-最佳方案.md; do
  if [ -f "$ROOT/$f" ]; then doc_count=$((doc_count + 1)); else fail_check "缺少文档: $f"; fi
done
[ "$doc_count" -eq 5 ] && pass "核心文档齐全"

secret_paths=("$ROOT/bootstrap.sh" "$ROOT/verify.sh" "$ROOT/README.md" "$ROOT/AGENTS.md" \
  "$ROOT/PLAN.md" "$ROOT/CONTRIBUTING.md" "$ROOT/docs" "$ROOT/scripts" "$ROOT/payload" "$ROOT/lib" \
  "$ROOT/export.sh" "$ROOT/modules/mac-setup" "$ROOT/modules/ai-profile" "$ROOT/modules/ide-config")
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
