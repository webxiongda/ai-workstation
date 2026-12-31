#!/usr/bin/env bash
# 新 Mac 一键还原：Homebrew 软件（formula / cask）、Node / npm / uv 全局工具、dotfiles。
# 用法：./scripts/install.sh [--dry-run] [--no-brew] [--no-casks] [--no-tools] [--no-dotfiles]
#   --no-brew      不装 Homebrew formula / cask（--config-only 时由 bootstrap 传入）
#   --no-casks     只装 formula，不装 GUI 应用（--no-gui 时由 bootstrap 传入）
#   --no-tools     不装 Node / npm / uv 全局工具
#   --no-dotfiles  不覆盖 .zshrc / .gitconfig / starship / ghostty
set -euo pipefail
source "$(dirname "$0")/lib.sh"

WITH_BREW=1
WITH_CASKS=1
WITH_TOOLS=1
WITH_DOTFILES=1
while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --no-brew) WITH_BREW=0 ;;
    --no-casks) WITH_CASKS=0 ;;
    --no-tools) WITH_TOOLS=0 ;;
    --no-dotfiles) WITH_DOTFILES=0 ;;
    -h|--help) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) printf '未知参数：%s\n' "$1" >&2; exit 2 ;;
  esac
  shift
done

FAILED=()
note_fail() { FAILED+=("$1"); warn "失败：$1"; }

run() {
  if [ "$DRY_RUN" = "1" ]; then
    info "[dry-run] $*"
    return 0
  fi
  "$@"
}

# ── 1. Homebrew：tap + formula，再逐个装 cask ─────────────────────────
install_brew() {
  [ "$WITH_BREW" = "1" ] || { info "跳过 Homebrew 软件（--no-brew）"; return 0; }
  local brewfile="$MODULE_ROOT/Brewfile"
  [ -f "$brewfile" ] || { warn "缺少 Brewfile，跳过"; return 0; }

  if ! have brew; then
    if [ "$DRY_RUN" = "1" ]; then
      info "[dry-run] 未找到 brew，会先安装 Homebrew"
    else
      info "安装 Homebrew（可能要求输入开机密码）"
      NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
        || { note_fail "Homebrew 安装"; return 0; }
      [ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
    fi
  fi

  # cask 单独装：本机若已有手动安装的同名 .app，brew bundle 会整体报错，逐个装才能只跳过那一个。
  local formula_file
  formula_file="$(mktemp)"
  grep -vE '^cask ' "$brewfile" | grep -vE "$BREW_EXCLUDE_REGEX" > "$formula_file" || true
  local n_formula n_cask
  n_formula="$(grep -c '^brew ' "$formula_file" || true)"
  n_cask="$(grep -c '^cask ' "$brewfile" || true)"
  info "Homebrew：${n_formula} 个 formula，${n_cask} 个 cask"

  if [ "$DRY_RUN" = "1" ]; then
    info "[dry-run] brew bundle install --no-upgrade --file <formula 清单>"
  elif have brew; then
    brew bundle install --no-upgrade --file "$formula_file" || note_fail "brew bundle（部分 formula）"
  fi
  rm -f "$formula_file"

  [ "$WITH_CASKS" = "1" ] || { info "跳过 GUI 应用（--no-casks）"; return 0; }
  local cask app_name dir present
  local inventory="$MODULE_ROOT/apps/installed-apps.tsv"
  while IFS= read -r cask; do
    [ -n "$cask" ] || continue
    # 同名 .app 已存在（手动装的、或由 ai-agent-stack 装的 Magpie / Orca）就不再交给 brew，避免「already an App」报错。
    app_name=""
    [ -f "$inventory" ] && app_name="$(awk -F'\t' -v c="$cask" 'NR>1 && $4==c {print $1; exit}' "$inventory")"
    present=0
    if [ -n "$app_name" ]; then
      for dir in $APP_DIRS; do
        [ -d "$dir/$app_name.app" ] && present=1
      done
    fi
    if [ "$present" = "1" ]; then
      info "已存在 ${app_name}.app，跳过 cask ${cask}"
      continue
    fi
    if [ "$DRY_RUN" = "1" ]; then
      info "[dry-run] brew install --cask ${cask}（已装则跳过）"
      continue
    fi
    have brew || break
    if brew list --cask "$cask" >/dev/null 2>&1; then
      info "已安装：$cask"
    elif brew install --cask "$cask"; then
      ok "安装：$cask"
    else
      # 最常见原因：/Applications 里已有手动安装的同名应用。
      note_fail "cask ${cask}（若已手动安装同名应用可忽略）"
    fi
  done < <(sed -nE 's/^cask "([^"]+)".*/\1/p' "$brewfile")
}

# ── 2. Node / npm / uv 全局工具 ─────────────────────────────────────────
install_tools() {
  [ "$WITH_TOOLS" = "1" ] || { info "跳过全局工具（--no-tools）"; return 0; }
  local tools="$MODULE_ROOT/tools"

  if have fnm && [ -s "$tools/node-version.txt" ]; then
    local ver
    ver="$(head -1 "$tools/node-version.txt")"
    run fnm install "$ver" || note_fail "fnm install $ver"
    run fnm default "$ver" || note_fail "fnm default $ver"
    if [ "$DRY_RUN" != "1" ]; then eval "$(fnm env --shell bash)"; fi
  elif [ -s "$tools/node-version.txt" ]; then
    warn "未找到 fnm，跳过 Node $(head -1 "$tools/node-version.txt")（Brewfile 里有 fnm，装完重跑）"
  fi

  local pkg
  if have npm && [ -s "$tools/npm-globals.txt" ]; then
    while IFS= read -r pkg; do
      [ -n "$pkg" ] && [ "${pkg#\#}" = "$pkg" ] || continue
      if npm ls -g --depth=0 "$pkg" >/dev/null 2>&1; then
        info "已安装 npm 包：$pkg"
      else
        run npm install -g "$pkg" || note_fail "npm -g $pkg"
      fi
    done < "$tools/npm-globals.txt"
  elif [ -s "$tools/npm-globals.txt" ]; then
    warn "未找到 npm，跳过 npm 全局包"
  fi

  if have uv && [ -s "$tools/uv-tools.txt" ]; then
    local installed_uv
    installed_uv="$(uv tool list 2>/dev/null || true)"
    while IFS= read -r pkg; do
      [ -n "$pkg" ] && [ "${pkg#\#}" = "$pkg" ] || continue
      if grep -qE "^$pkg " <<<"$installed_uv"; then
        info "已安装 uv 工具：$pkg"
      else
        run uv tool install "$pkg" || note_fail "uv tool $pkg"
      fi
    done < "$tools/uv-tools.txt"
  elif [ -s "$tools/uv-tools.txt" ]; then
    warn "未找到 uv，跳过 uv 工具"
  fi
}

# ── 3. dotfiles：复制（不是软链），仓库移动也不会把 shell 弄坏 ─────────────
install_dotfiles() {
  [ "$WITH_DOTFILES" = "1" ] || { info "跳过 dotfiles（--no-dotfiles）"; return 0; }
  local rel src dst tmp
  for rel in "${DOTFILES[@]}"; do
    src="$MODULE_ROOT/dotfiles/$rel"
    dst="$TARGET_HOME/$rel"
    [ -f "$src" ] || { warn "仓库缺少 dotfiles/${rel}，跳过"; continue; }
    tmp="$(mktemp)"
    render_home "$src" "$tmp" "__HOME__/" "$TARGET_HOME/"
    if [ -f "$dst" ] && [ ! -L "$dst" ] && cmp -s "$tmp" "$dst"; then
      info "未变化：~/$rel"
      rm -f "$tmp"
      continue
    fi
    if [ "$DRY_RUN" = "1" ]; then
      info "[dry-run] 写入 ~/${rel}（原文件先备份）"
      rm -f "$tmp"
      continue
    fi
    backup_path "$dst"
    mkdir -p "$(dirname "$dst")"
    rm -f "$dst"
    mv "$tmp" "$dst"
    chmod 644 "$dst"
    ok "写入 ~/$rel"
  done

  # 机器相关配置只播种一次，之后永不覆盖：代理端口、keychain 读取、外置盘路径都在这里。
  if [ ! -f "$TARGET_HOME/.zshrc.local" ]; then
    if [ "$DRY_RUN" = "1" ]; then
      info "[dry-run] 生成 ~/.zshrc.local"
    else
      cp "$MODULE_ROOT/dotfiles/.zshrc.local.example" "$TARGET_HOME/.zshrc.local"
      chmod 600 "$TARGET_HOME/.zshrc.local"
      ok "已生成 ~/.zshrc.local（按本机情况填写，不会入库）"
    fi
  else
    info "保留现有 ~/.zshrc.local"
  fi
}

[ "$(uname -s)" = "Darwin" ] || [ "$WITH_BREW" = "0" ] || die "Homebrew 软件还原只支持 macOS（可加 --no-brew）"
info "mac-setup：软件 + 全局工具 + dotfiles → $TARGET_HOME"
[ "$DRY_RUN" = "1" ] && info "dry-run：只打印，不修改"

install_brew
install_tools
install_dotfiles

if [ "${#FAILED[@]}" -gt 0 ]; then
  warn "以下 ${#FAILED[@]} 项未成功（其余已完成）："
  printf '  - %s\n' "${FAILED[@]}" >&2
  exit 1
fi
ok "mac-setup 完成；新开终端或 exec zsh 生效"
