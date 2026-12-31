#!/usr/bin/env bash
# 把本机个人 AI 配置（全局规则、Skills、子代理、命令、OpenCode 个人设置、~/.agents 脚本与自测）导出到本模块。
# 用法：./scripts/export.sh [--private <private.tsv>]
# 私有值（IP、飞书 ID、真名等）写在 ~/.config/ai-workstation/private.tsv（KEY<TAB>VALUE，不入库），导出时替换成占位符。
set -euo pipefail
exec python3 "$(dirname "$0")/profile.py" export "$@"
