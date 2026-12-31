#!/usr/bin/env bash
# 从本机收集 VSCode + OpenIDEA（以及 IDEA，如果还装着）配置到仓库。
set -euo pipefail
source "$(dirname "$0")/lib.sh"

OUT="${OUT_DIR:-$REPO_ROOT}"

# ---------- VSCode（没装时保留仓库里已有的 vscode/，不删除） ----------
export_vscode() {
log "导出 VSCode 配置"
rm -rf "$OUT/vscode" && mkdir -p "$OUT/vscode"
for f in settings.json keybindings.json tasks.json; do
  [[ -f "$VSCODE_USER_DIR/$f" ]] && cp "$VSCODE_USER_DIR/$f" "$OUT/vscode/"
done
for d in snippets prompts; do
  [[ -d "$VSCODE_USER_DIR/$d" ]] && cp -R "$VSCODE_USER_DIR/$d" "$OUT/vscode/"
done
# argv.json 去掉本机唯一的 crash-reporter-id
# 本机 HOME 路径换成占位符，导入时再还原
[[ -f "$OUT/vscode/settings.json" ]] && sed -i '' "s#${HOME}/#__HOME__/#g" "$OUT/vscode/settings.json"
if [[ -f "$VSCODE_DOT_DIR/argv.json" ]]; then
  grep -v 'crash-reporter-id' "$VSCODE_DOT_DIR/argv.json" > "$OUT/vscode/argv.json"
fi

CODE="$(find_code_bin || true)"
if [[ -n "$CODE" ]]; then
  "$CODE" --list-extensions | sort -f > "$OUT/vscode/extensions.txt"
  log "扩展数：$(wc -l < "$OUT/vscode/extensions.txt" | tr -d ' ')"
else
  warn "没找到 code 命令，跳过扩展列表"
fi
}
if [[ -d "$VSCODE_USER_DIR" ]]; then
  export_vscode
else
  warn "没找到 VSCode 用户目录，保留仓库里已有的 vscode/"
fi

# ---------- OpenIDEA ----------
if [[ -f "$OPENIDEA_DIR/settings.toml" ]]; then
  log "导出 OpenIDEA 配置"
  rm -rf "$OUT/openidea" && mkdir -p "$OUT/openidea"
  # lastRunVersion 是本机运行状态，不同步；HOME 路径换成占位符
  grep -v '^lastRunVersion' "$OPENIDEA_DIR/settings.toml" \
    | sed "s#${HOME}/#__HOME__/#g" > "$OUT/openidea/settings.toml"
else
  warn "没找到 OpenIDEA 配置：$OPENIDEA_DIR/settings.toml，跳过"
fi

# ---------- IDEA（已卸载时保留仓库里的旧备份，不删除） ----------
IDEA_DIR="$(find_idea_dir || true)"
if [[ -z "$IDEA_DIR" ]]; then
  warn "没找到 IntelliJ IDEA 配置目录，保留仓库里已有的 idea/"
else
  log "导出 IDEA 配置：$(basename "$IDEA_DIR")"
  rm -rf "$OUT/idea" && mkdir -p "$OUT/idea/options"
  basename "$IDEA_DIR" > "$OUT/idea/VERSION"
  for d in codestyles keymaps colors templates fileTemplates inspection; do
    [[ -d "$IDEA_DIR/$d" ]] && cp -R "$IDEA_DIR/$d" "$OUT/idea/"
  done
  for f in disabled_plugins.txt idea.vmoptions; do
    [[ -f "$IDEA_DIR/$f" ]] && cp "$IDEA_DIR/$f" "$OUT/idea/"
  done
  for f in "${IDEA_OPTIONS[@]}"; do
    if [[ -f "$IDEA_DIR/options/$f" ]]; then
      mkdir -p "$OUT/idea/options/$(dirname "$f")"
      cp "$IDEA_DIR/options/$f" "$OUT/idea/options/$f"
    fi
  done
  # 本机 HOME 路径换成占位符，导入时再还原成新机器的 HOME
  find "$OUT/idea/options" -name '*.xml' -type f -print0 | while IFS= read -r -d '' x; do
    sed -i '' "s#${HOME}/#__HOME__/#g" "$x"
  done
  # 第三方插件只记 ID 列表，不打包 jar
  if [[ -d "$IDEA_DIR/plugins" ]]; then
    ls "$IDEA_DIR/plugins" | sort > "$OUT/idea/plugins.txt"
  fi
fi

# ---------- 凭据扫描：发现疑似密钥就失败 ----------
log "扫描疑似凭据"
# 只扫存在的目录：传入不存在的路径会让 grep 返回 2，导致扫描被静默跳过
SCAN_DIRS=()
for d in vscode idea openidea; do [[ -d "$OUT/$d" ]] && SCAN_DIRS+=("$OUT/$d"); done
if [[ ${#SCAN_DIRS[@]} -gt 0 ]] && grep -rIniE '(password|passwd|secret|api[_-]?key|access[_-]?token)"?[[:space:]]*[:=][[:space:]]*"[^"$]{6,}' \
     "${SCAN_DIRS[@]}"; then
  die "发现疑似凭据，请手动处理后再提交"
fi
log "导出完成：$OUT"
