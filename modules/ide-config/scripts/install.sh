#!/usr/bin/env bash
# 一键把仓库里的 VSCode + OpenIDEA 配置导入到这台 Mac。
# 用法：./scripts/install.sh [--no-apps] [--no-extensions] [--only vscode|openidea|idea]
# 默认导入 vscode + openidea；idea/ 是 IntelliJ IDEA 的旧配置备份，只在 --only idea 时导入。
set -euo pipefail
source "$(dirname "$0")/lib.sh"

INSTALL_APPS=1
INSTALL_EXT=1
ONLY=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-apps) INSTALL_APPS=0 ;;
    --no-extensions) INSTALL_EXT=0 ;;
    --only) ONLY="${2:-}"; shift ;;
    -h|--help) sed -n '2,4p' "$0"; exit 0 ;;
    *) die "未知参数：$1" ;;
  esac
  shift
done
[[ -z "$ONLY" || "$ONLY" == vscode || "$ONLY" == openidea || "$ONLY" == idea ]] || die "--only 只能是 vscode、openidea 或 idea"

STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_ROOT="${BACKUP_ROOT:-$HOME/.ide-config-backup/$STAMP}"

# 覆盖前先备份目标文件
backup_and_copy() {
  local src="$1" dst="$2"
  if [[ -e "$dst" ]]; then
    local rel="${dst#$HOME/}"
    mkdir -p "$BACKUP_ROOT/$(dirname "$rel")"
    cp -R "$dst" "$BACKUP_ROOT/$rel"
    rm -rf "$dst"
  fi
  mkdir -p "$(dirname "$dst")"
  cp -R "$src" "$dst"
}

ensure_cask() {
  local cask="$1" app="$2"
  [[ $INSTALL_APPS -eq 1 ]] || return 0
  if [[ -d "/Applications/$app" ]]; then log "$app 已安装"; return 0; fi
  command -v brew >/dev/null 2>&1 || { warn "没有 Homebrew，跳过安装 $app（先装 https://brew.sh）"; return 0; }
  log "brew 安装 $cask"
  brew install --cask "$cask"
}

install_vscode() {
  local src="$REPO_ROOT/vscode"
  [[ -d "$src" ]] || { warn "仓库里没有 vscode/，跳过"; return; }
  ensure_cask visual-studio-code "Visual Studio Code.app"
  log "导入 VSCode 配置 -> $VSCODE_USER_DIR"
  for f in settings.json keybindings.json tasks.json snippets prompts; do
    [[ -e "$src/$f" ]] && backup_and_copy "$src/$f" "$VSCODE_USER_DIR/$f"
  done
  [[ -f "$VSCODE_USER_DIR/settings.json" ]] && sed -i '' "s#__HOME__/#${HOME}/#g" "$VSCODE_USER_DIR/settings.json"
  [[ -f "$src/argv.json" ]] && backup_and_copy "$src/argv.json" "$VSCODE_DOT_DIR/argv.json"

  if [[ $INSTALL_EXT -eq 1 && -f "$src/extensions.txt" ]]; then
    local code; code="$(find_code_bin || true)"
    if [[ -z "$code" ]]; then
      warn "没找到 code 命令，跳过扩展安装"
    else
      local ok=0 fail=0
      while IFS= read -r ext; do
        [[ -z "$ext" || "$ext" == \#* ]] && continue
        if "$code" --install-extension "$ext" --force >/dev/null 2>&1; then
          ok=$((ok+1))
        else
          fail=$((fail+1)); warn "扩展安装失败：$ext"
        fi
      done < "$src/extensions.txt"
      log "扩展安装完成：成功 $ok，失败 $fail"
    fi
  fi
}

# OpenIDEA 没有 brew cask，从 GitHub Release 下载 .app
ensure_openidea_app() {
  [[ $INSTALL_APPS -eq 1 ]] || return 0
  if [[ -d "$APPS_DIR/OpenIDEA.app" ]]; then log "OpenIDEA.app 已安装"; return 0; fi
  local arch; arch="$([[ "$(uname -m)" == arm64 ]] && echo aarch64 || echo x64)"
  local url="https://github.com/l0ng-ai/openidea/releases/latest/download/OpenIDEA_${arch}.app.tar.gz"
  local tmp; tmp="$(mktemp -d)"
  log "下载 OpenIDEA：$url"
  if curl -fL --retry 2 -o "$tmp/openidea.tar.gz" "$url" && tar -xzf "$tmp/openidea.tar.gz" -C "$tmp" \
     && [[ -d "$tmp/OpenIDEA.app" ]]; then
    mv "$tmp/OpenIDEA.app" "$APPS_DIR/"
    log "OpenIDEA 已安装到 $APPS_DIR"
  else
    warn "OpenIDEA 下载或解压失败，请手动从 https://github.com/l0ng-ai/openidea/releases 安装"
  fi
  rm -rf "$tmp"
}

install_openidea() {
  local src="$REPO_ROOT/openidea"
  [[ -f "$src/settings.toml" ]] || { warn "仓库里没有 openidea/settings.toml，跳过"; return; }
  ensure_openidea_app
  log "导入 OpenIDEA 配置 -> $OPENIDEA_DIR"
  backup_and_copy "$src/settings.toml" "$OPENIDEA_DIR/settings.toml"
  sed -i '' "s#__HOME__/#${HOME}/#g" "$OPENIDEA_DIR/settings.toml"
  chmod 600 "$OPENIDEA_DIR/settings.toml"
}

install_idea() {
  local src="$REPO_ROOT/idea"
  [[ -d "$src" ]] || { warn "仓库里没有 idea/，跳过"; return; }
  ensure_cask intellij-idea "IntelliJ IDEA.app"
  # 目标目录：本机已有的最新版本；没启动过 IDEA 就用仓库记录的版本
  local dst; dst="$(find_idea_dir || true)"
  [[ -n "$dst" ]] || dst="$JETBRAINS_DIR/$(cat "$src/VERSION")"
  log "导入 IDEA 配置 -> $dst"
  for d in codestyles keymaps colors templates fileTemplates inspection; do
    [[ -d "$src/$d" ]] && backup_and_copy "$src/$d" "$dst/$d"
  done
  for f in disabled_plugins.txt idea.vmoptions; do
    [[ -f "$src/$f" ]] && backup_and_copy "$src/$f" "$dst/$f"
  done
  # options 按文件合并：只覆盖仓库里有的，保留本机其他状态文件
  while IFS= read -r -d '' f; do
    local rel="${f#$src/options/}"
    backup_and_copy "$f" "$dst/options/$rel"
    sed -i '' "s#__HOME__/#${HOME}/#g" "$dst/options/$rel"
  done < <(find "$src/options" -type f -print0)
  if [[ -s "$src/plugins.txt" ]]; then
    warn "IDEA 第三方插件需在 IDE 里安装：$(tr '\n' ' ' < "$src/plugins.txt")"
  fi
}

[[ -z "$ONLY" || "$ONLY" == vscode ]] && install_vscode
[[ -z "$ONLY" || "$ONLY" == openidea ]] && install_openidea
[[ "$ONLY" == idea ]] && install_idea

if [[ -d "$BACKUP_ROOT" ]]; then
  log "原有配置已备份到：$BACKUP_ROOT"
fi
log "全部完成。如果 VSCode / OpenIDEA 正在运行，请重启后生效。"
