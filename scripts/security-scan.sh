#!/usr/bin/env bash
# AgentShield wrapper for the ai-workstation integration.
# Pinned package: ecc-agentshield@1.6.0. Override with AGENTSHIELD_VERSION.
#
# 用法：
#   ./scripts/security-scan.sh [path] [--format terminal|json|markdown|html|sarif]
#   ./scripts/security-scan.sh --help
#   ./scripts/security-scan.sh --dry-run

set -euo pipefail

VERSION="${AGENTSHIELD_VERSION:-1.6.0}"
TARGET="${HOME}/.config/opencode"
FORMAT="terminal"
DRY_RUN=0

usage() {
  cat <<'EOF'
AgentShield · 扫描 OpenCode / Agent 配置安全风险

用法：
  security-scan.sh [path] [--format terminal|json|markdown|html|sarif]
  security-scan.sh --help
  security-scan.sh --dry-run

默认扫描 ~/.config/opencode，使用固定版本 ecc-agentshield@1.6.0。
若本机已安装 agentshield，则直接使用本机命令，不联网。
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -p|--path) [ "$#" -ge 2 ] || { echo "缺少 path" >&2; exit 2; }; TARGET="$2"; shift 2 ;;
    -f|--format)
      [ "$#" -ge 2 ] || { echo "缺少 format" >&2; exit 2; }
      FORMAT="$2"; shift 2 ;;
    terminal|json|markdown|html|sarif) FORMAT="$1"; shift ;;
    -*) echo "未知参数：$1" >&2; exit 2 ;;
    *) TARGET="$1"; shift ;;
  esac
done

case "$FORMAT" in
  terminal|json|markdown|html|sarif) ;;
  *) echo "不支持的 format：$FORMAT" >&2; exit 2 ;;
esac

if [ ! -e "$TARGET" ]; then
  echo "目标不存在：$TARGET" >&2
  exit 2
fi

if command -v agentshield >/dev/null 2>&1; then
  CMD=(agentshield scan --path "$TARGET" --format "$FORMAT")
else
  echo "使用 npx ecc-agentshield@$VERSION（未检测到本机 agentshield）" >&2
  CMD=(npx --yes "ecc-agentshield@$VERSION" scan --path "$TARGET" --format "$FORMAT")
fi

if [ "$DRY_RUN" = "1" ]; then
  printf '[dry-run]'
  printf ' %q' "${CMD[@]}"
  printf '\n'
  exit 0
fi

exec "${CMD[@]}"
