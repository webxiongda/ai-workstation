#!/usr/bin/env bash
# 终端 / 控制台环境：调用 terminal-setup（优先用 ai-workstation 内置的 modules/terminal-setup，MIT）
#
# 这层只负责「看起来舒服、命令顺手」：Zsh、Starship、eza/bat/fd/rg、fzf、zoxide、
# lazygit、delta、字体等。它不碰 OpenCode 的规则 / Skills / MCP。
#
# 重要顺序：terminal-setup 会重写 ~/.zshrc（先备份），所以必须在 deploy_config
# 之前运行；之后 ai-agent-stack 再往 ~/.zshrc 追加自己的集成块。

# 上游 webxiongda/terminal-setup 已删除：默认用同级内置模块；仅在显式设置 TERMINAL_REPO 时才 git clone。
TERMINAL_BUNDLED_DIR="$(cd "$REPO_ROOT/.." 2>/dev/null && pwd)/terminal-setup"
TERMINAL_REPO="${TERMINAL_REPO:-}"
if [ -z "${TERMINAL_SETUP_DIR:-}" ] && [ -f "$TERMINAL_BUNDLED_DIR/setup.sh" ]; then
  TERMINAL_DIR="$TERMINAL_BUNDLED_DIR"
else
  TERMINAL_DIR="${TERMINAL_SETUP_DIR:-$AI_STACK_HOME/vendor/terminal-setup}"
fi

terminal_stack_present() {
  [ -f "$TERMINAL_DIR/setup.sh" ] && [ -d "$TERMINAL_DIR/configs" ]
}

ensure_terminal_setup() {
  if terminal_stack_present; then
    ok "terminal-setup 已就绪：$TERMINAL_DIR"
    return 0
  fi
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] git clone --depth 1 $TERMINAL_REPO $TERMINAL_DIR"
    return 0
  fi
  [ -n "$TERMINAL_REPO" ] || die "找不到 terminal-setup：$TERMINAL_DIR 不存在；请用 ai-workstation 的 modules/terminal-setup，或设置 TERMINAL_SETUP_DIR / TERMINAL_REPO"
  have git || die "缺少 git，无法获取 terminal-setup"
  mkdir -p "$(dirname "$TERMINAL_DIR")"
  info "获取 terminal-setup：$TERMINAL_REPO"
  git clone --depth 1 "$TERMINAL_REPO" "$TERMINAL_DIR"
  ok "terminal-setup 已克隆到 $TERMINAL_DIR"
}

install_terminal_stack() {
  step "终端与控制台环境"

  if [ "${WITH_TERMINAL:-0}" != "1" ]; then
    dim "未启用 --with-terminal，跳过终端美化（不影响 OpenCode）"
    return 0
  fi

  if [ "$DRY_RUN" = "1" ]; then
    if terminal_stack_present; then
      dim "[dry-run] bash $TERMINAL_DIR/setup.sh --dry-run --skip-node"
    else
      dim "[dry-run] git clone --depth 1 $TERMINAL_REPO $TERMINAL_DIR"
      dim "[dry-run] bash $TERMINAL_DIR/setup.sh --dry-run --skip-node"
    fi
    return 0
  fi

  ensure_terminal_setup

  # --skip-node：Node 由 ai-agent-stack 的 base 层统一安装，避免两套版本管理器打架。
  # </dev/null：让 terminal-setup 的可选工具（Zellij / Yazi）在无人值守时默认跳过。
  info "执行 terminal-setup（会先备份 ~/.zshrc 与 starship.toml）"
  if bash "$TERMINAL_DIR/setup.sh" --skip-node </dev/null; then
    ok "终端环境完成"
    dim "如需安装可选工具：cd $TERMINAL_DIR && ./setup.sh --skip-node"
  else
    warn "terminal-setup 未完全成功；OpenCode 配置不受影响"
    warn "可稍后重试：cd $TERMINAL_DIR && ./setup.sh --skip-node"
  fi
}

verify_terminal_stack() {
  # 供 verify.sh 调用：终端层是可选能力，缺失只记 WARN。
  local missing=""
  local cmd
  for cmd in zsh starship eza bat fd rg fzf zoxide lazygit delta; do
    have "$cmd" || missing="$missing $cmd"
  done

  if [ -z "$missing" ]; then
    pass "终端工具齐全（zsh / starship / eza / bat / fd / rg / fzf / zoxide / lazygit / delta）"
  else
    warn_check "终端工具未安装：$missing（可选；运行 ./bootstrap.sh --with-terminal）"
  fi

  if [ -f "$TARGET_HOME/.config/starship.toml" ]; then
    pass "Starship 配置存在"
  else
    warn_check "缺少 ~/.config/starship.toml（可选；terminal-setup 会生成）"
  fi

  if [ -f "$TARGET_HOME/.zshrc" ] && grep -qF "starship init zsh" "$TARGET_HOME/.zshrc" 2>/dev/null; then
    pass ".zshrc 已接入 Starship"
  else
    warn_check ".zshrc 未接入 Starship（可选；运行 ./bootstrap.sh --with-terminal）"
  fi
}
