#!/usr/bin/env bash
# 安装 AI 工具链：OpenCode、npm 全局工具、uv 工具、可选 GUI 应用。

install_opencode() {
  step "4/5 OpenCode V2"
  if have opencode && [ "${UPGRADE:-0}" != "1" ]; then
    local v major
    v="$(opencode --version 2>/dev/null | head -1)"
    major="$(version_major "$v")"
    if [ "${major:-0}" -ge 2 ]; then
      ok "OpenCode 已安装: $v"
      return 0
    fi
    warn "检测到 OpenCode $v（低于 V2），将安装 V2"
  fi

  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] curl -fsSL https://opencode.ai/v2/install | bash -s -- --no-modify-path"
    return 0
  fi

  info "使用官方安装脚本安装 OpenCode V2"
  if ! curl -fsSL https://opencode.ai/v2/install | bash -s -- --no-modify-path; then
    die "OpenCode 安装失败；请检查网络后重试。"
  fi

  mkdir -p "$TARGET_HOME/.local/bin"
  if [ -x "$TARGET_HOME/.opencode/bin/opencode" ]; then
    ln -sf "$TARGET_HOME/.opencode/bin/opencode" "$TARGET_HOME/.local/bin/opencode"
    [ -e "$TARGET_HOME/.opencode/bin/opencode2" ] && ln -sf "$TARGET_HOME/.opencode/bin/opencode2" "$TARGET_HOME/.local/bin/opencode2"
    ok "OpenCode 安装完成: $("$TARGET_HOME/.opencode/bin/opencode" --version 2>/dev/null | head -1)"
  else
    warn "安装脚本完成，但未找到 ~/.opencode/bin/opencode；请检查输出。"
  fi
}

install_npm_globals() {
  step "4.2/5 npm 全局工具"
  if ! have npm; then
    warn "npm 不可用，跳过 lark-cli / chrome-devtools-mcp"
    return 0
  fi
  info "安装 @larksuite/cli（飞书 CLI）"
  run npm install -g --no-fund --no-audit @larksuite/cli || warn "lark-cli 安装失败"
  info "安装 chrome-devtools-mcp（本地浏览器调试 MCP）"
  run npm install -g --no-fund --no-audit chrome-devtools-mcp || warn "chrome-devtools-mcp 安装失败"
}

install_magpie() {
  step "4.3/5 Magpie（模型网关）"
  if [ -d "/Applications/magpie.app" ]; then
    ok "Magpie 已安装"
    return 0
  fi
  run brew install --cask magpie || warn "Magpie 安装失败；可从 https://usemagpie.ai 手动下载"
}

install_dmg_app() {
  local app_name="$1"
  local url="$2"
  local app_path="/Applications/${app_name}.app"

  if [ -d "$app_path" ]; then
    ok "$app_name 已安装"
    return 0
  fi
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] download $url -> /Applications/$app_name.app"
    return 0
  fi

  local tmp mount src
  tmp="$(mktemp -d)"
  info "下载 $app_name"
  if ! curl -fL --retry 3 --connect-timeout 15 -o "$tmp/app.dmg" "$url"; then
    warn "$app_name 下载失败：$url"
    rm -rf "$tmp"
    return 1
  fi
  mount="$(hdiutil attach -nobrowse -quiet "$tmp/app.dmg" 2>/dev/null | sed -n 's|.*\(/Volumes/.*\)|\1|p' | head -1)"
  if [ -z "${mount:-}" ]; then
    warn "$app_name DMG 挂载失败"
    rm -rf "$tmp"
    return 1
  fi
  src="$(find "$mount" -maxdepth 1 -name '*.app' -print -quit 2>/dev/null)"
  if [ -z "${src:-}" ]; then
    warn "$app_name DMG 里没找到 .app"
    hdiutil detach "$mount" -quiet >/dev/null 2>&1 || true
    rm -rf "$tmp"
    return 1
  fi
  if cp -R "$src" /Applications/ 2>/dev/null; then
    xattr -dr com.apple.quarantine "$app_path" 2>/dev/null || true
    ok "$app_name 安装完成"
  else
    warn "$app_name 复制到 /Applications 失败（权限？）。请手动把 DMG 里的 app 拖进去。"
  fi
  hdiutil detach "$mount" -quiet >/dev/null 2>&1 || true
  rm -rf "$tmp"
}

install_orca() {
  step "4.4/5 Orca（多智能体 ADE）"
  local arch_name
  if is_apple_silicon; then
    arch_name="arm64"
  else
    arch_name="x64"
  fi
  install_dmg_app "Orca" "https://github.com/stablyai/orca/releases/latest/download/orca-macos-${arch_name}.dmg" \
    || warn "Orca 安装失败；可从 https://orca.dev/download 手动安装"
}

install_ego() {
  step "4.5/5 ego lite（浏览器自动化）"
  local arch_name
  if is_apple_silicon; then
    arch_name="arm64"
  else
    arch_name="x64"
  fi
  install_dmg_app "ego lite" "https://cdn.ego.app/setup/macos/${arch_name}/egolite-Y7MbxKIuhzFB.dmg" \
    || warn "ego lite 安装失败；可从 https://lite.ego.app/download 手动安装"
}

install_cua_driver() {
  step "4.6/5 Cua Driver（桌面自动化）"
  if have cua-driver; then
    ok "cua-driver 已安装: $(cua-driver --version 2>/dev/null | head -1)"
    return 0
  fi
  if [ "$DRY_RUN" = "1" ]; then
    dim "[dry-run] curl -fsSL https://cua.ai/driver/install.sh | bash"
    return 0
  fi
  info "使用官方脚本安装 Cua Driver"
  if curl -fsSL https://cua.ai/driver/install.sh | bash; then
    hash -r 2>/dev/null || true
    ok "Cua Driver 安装完成（首次使用需手动授权辅助功能 / 屏幕录制）"
  else
    warn "Cua Driver 安装失败；可从 https://cua.ai/docs/cua-driver 手动安装"
  fi
}

install_tools() {
  install_opencode
  install_npm_globals
  install_uv_tools

  if [ "$WITH_GUI" = "1" ]; then
    install_magpie
    install_orca
    install_ego
    install_cua_driver
  else
    warn "未启用 GUI 应用（Magpie / Orca / ego / Cua Driver）。加 --with-gui 可安装。"
  fi
}
