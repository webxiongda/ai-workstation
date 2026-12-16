#!/usr/bin/env bash
# 基础依赖：Homebrew、命令行工具、Node、uv 工具。

ensure_homebrew() {
  ensure_brew_shellenv
  if have brew; then
    ok "Homebrew 已安装：$(brew --version 2>/dev/null | head -1)"
    return 0
  fi

  step "安装 Homebrew"
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
    return 0
  fi
  confirm "未检测到 Homebrew，是否现在安装？" || die "已取消；请先安装 Homebrew"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  ensure_brew_shellenv
  have brew || die "Homebrew 安装后仍找不到 brew；请检查 /opt/homebrew/bin 是否在 PATH"
  ok "Homebrew 安装完成"
}

install_base_packages() {
  step "安装基础命令行工具"
  ensure_homebrew

  local formulae="git gh jq ripgrep fd fzf zoxide eza bat starship uv node fnm shellcheck"
  local f
  for f in $formulae; do
    if brew list --formula "$f" >/dev/null 2>&1; then
      dim "已安装：$f"
    else
      if ! run brew install "$f"; then
        warn "安装 $f 失败（可稍后重试：brew install $f）"
      fi
    fi
  done

  install_node
  hash -r 2>/dev/null || true
  ok "基础工具就绪"
}

install_node() {
  step "安装 Node.js"
  if have node && have npm; then
    ok "Node 已安装：$(node --version) / npm $(npm --version)"
    return 0
  fi
  if ! have fnm; then
    warn "fnm 不可用，跳过 Node 安装；请手动安装 Node 24+ 后重跑"
    return 0
  fi
  eval "$(fnm env --shell bash)" 2>/dev/null || true
  if ! fnm list 2>/dev/null | grep -q 'v24'; then
    if ! run fnm install 24; then
      warn "fnm 安装 Node 24 失败；请检查网络后重试"
      return 0
    fi
  fi
  run fnm default 24 || true
  run fnm use 24 || true
  eval "$(fnm env --shell bash)" 2>/dev/null || true
  if have node; then
    ok "Node 就绪：$(node --version) / npm $(npm --version)"
  else
    warn "Node 仍不可用；后续 npm 工具会跳过"
  fi
}

install_uv_tools() {
  step "安装 MCP 依赖（uv tool）"
  if ! have uv; then
    warn "uv 不可用，跳过 mcp-server-fetch / mcp-server-git"
    return 0
  fi
  local tool
  for tool in mcp-server-fetch mcp-server-git; do
    if uv tool list 2>/dev/null | grep -q "^$tool"; then
      dim "已安装：$tool"
    else
      if ! run uv tool install "$tool"; then
        warn "安装 $tool 失败（可稍后重试：uv tool install $tool）"
      fi
    fi
  done
  ok "uv 工具就绪"
}
