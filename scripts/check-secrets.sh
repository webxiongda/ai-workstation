#!/usr/bin/env bash
# 常见凭据扫描：提交前 / 安装后检查。
# 用法：./scripts/check-secrets.sh [目录或文件...]
# 退出码：0 = 未发现；1 = 发现疑似凭据或 .env 文件。

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

TARGETS=("$@")
if [ "${#TARGETS[@]}" -eq 0 ]; then
  TARGETS=("$ROOT")
fi

PATTERNS=(
  'gh[pousr]_[A-Za-z0-9]{20,}'
  'github_pat_[A-Za-z0-9_]{20,}'
  'sk-[A-Za-z0-9]{20,}'
  'AKIA[0-9A-Z]{16}'
  'xox[baprs]-[A-Za-z0-9-]{10,}'
  'glpat-[A-Za-z0-9_-]{20,}'
  '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'
)

FOUND=0
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

scan_file() {
  local file="$1"
  local p
  for p in "${PATTERNS[@]}"; do
    if grep -n -I -E "$p" "$file" >/dev/null 2>&1; then
      grep -n -I -E "$p" "$file" | sed "s|^|$file:|" >> "$TMP"
      FOUND=1
    fi
  done
}

for target in "${TARGETS[@]}"; do
  if [ -d "$target" ]; then
    while IFS= read -r -d '' file; do
      scan_file "$file"
    done < <(find "$target" -type f \
      ! -path '*/.git/*' \
      ! -path '*/node_modules/*' \
      ! -path '*/dist/*' \
      ! -path '*/build/*' \
      ! -name '*.png' ! -name '*.jpg' ! -name '*.jpeg' ! -name '*.gif' \
      ! -name '*.webp' ! -name '*.ico' ! -name '*.pdf' ! -name '*.zip' \
      ! -name '*.dmg' ! -name '*.woff' ! -name '*.woff2' -print0 2>/dev/null)
  elif [ -f "$target" ]; then
    scan_file "$target"
  else
    echo "跳过不存在的路径：$target" >&2
  fi
done

# .env 文件（允许 .env.example）
while IFS= read -r -d '' f; do
  case "$f" in
    *.example|*.sample|*.template) ;;
    *)
      echo "发现 .env 文件（可能含凭据）：$f" >> "$TMP"
      FOUND=1
      ;;
  esac
done < <(find "${TARGETS[@]}" -type f \( -name '.env' -o -name '.env.*' \) -print0 2>/dev/null)

if [ "$FOUND" -eq 1 ]; then
  echo "${RED:-}发现疑似凭据 / 敏感文件：${NC:-}" >&2
  cat "$TMP" >&2
  echo >&2
  echo "处理建议：" >&2
  echo "  1. 立即轮换对应密钥；" >&2
  echo "  2. 从工作区移除，改成环境变量 / keychain 占位符；" >&2
  echo "  3. 如果已提交，使用 git filter-repo 清理历史并强推。" >&2
  exit 1
fi

echo "未发现常见明文凭据。"
exit 0
