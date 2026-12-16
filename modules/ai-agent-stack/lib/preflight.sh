#!/usr/bin/env bash
# 安装前检查：系统、架构、Xcode CLT、磁盘、网络。
# 只读检查；不做任何修改。

preflight_checks() {
  step "1/5 环境检查"

  if ! is_macos; then
    if [ "${CONFIG_ONLY:-0}" = "1" ]; then
      warn "非 macOS，仅部署配置（--config-only）"
      return 0
    fi
    die "完整安装目前只支持 macOS；Linux 可先用 --config-only 部署配置。"
  fi

  local ver major
  ver="$(sw_vers -productVersion)"
  major="$(printf '%s' "$ver" | cut -d. -f1)"
  ok "macOS $ver（$(uname -m)）"

  if [ "${major:-0}" -lt 14 ] 2>/dev/null; then
    warn "macOS 低于 14：Cua Driver 桌面自动化不可用，其余功能正常"
  fi

  if ! xcode-select -p >/dev/null 2>&1; then
    warn "未安装 Xcode Command Line Tools（后续 git / brew 可能不可用）"
    if [ "${CONFIG_ONLY:-0}" != "1" ]; then
      die "请先运行：xcode-select --install，完成后再重跑 ./bootstrap.sh"
    fi
  else
    ok "Xcode CLT 已安装"
  fi

  if [ "${CONFIG_ONLY:-0}" != "1" ]; then
    local free_kb
    free_kb="$(df -k / 2>/dev/null | awk 'NR==2 {print $4}')"
    if [ -n "${free_kb:-}" ] && [ "$free_kb" -lt 5242880 ] 2>/dev/null; then
      warn "根分区可用空间不足 5GB（当前 $((free_kb / 1024 / 1024))GB）"
    else
      ok "磁盘空间充足"
    fi
  fi

  if [ "$(id -u)" = "0" ]; then
    warn "正在以 root 运行；Homebrew 不允许 root，请换普通用户"
  fi

  if curl -fsI --max-time 8 https://github.com >/dev/null 2>&1; then
    ok "网络：github.com 可达"
  else
    warn "网络：github.com 不可达；请检查代理 / DNS"
  fi
  if curl -fsI --max-time 8 https://opencode.ai >/dev/null 2>&1; then
    ok "网络：opencode.ai 可达"
  else
    warn "网络：opencode.ai 不可达；OpenCode 安装可能失败"
  fi

  if have brew; then
    ok "Homebrew：$(brew --version 2>/dev/null | head -1)"
  else
    warn "Homebrew 未安装；下一步会询问是否安装"
  fi
}

print_install_plan() {
  step "安装计划"
  cat <<EOF
  profile      : ${PROFILE:-team}
  config-only  : ${CONFIG_ONLY:-0}
  with-gui     : ${WITH_GUI:-0}
  with-terminal: ${WITH_TERMINAL:-0}
  target home  : ${TARGET_HOME:-$HOME}
  repo         : ${REPO_ROOT:-$(pwd)}
  backups      : ${AI_STACK_HOME:-$HOME/.ai-agent-stack}/backups/<时间戳>/
EOF
  if [ "${DRY_RUN:-0}" = "1" ]; then
    warn "dry-run：只打印，不写入"
  fi
}

# 兼容旧入口
preflight() { preflight_checks; }
