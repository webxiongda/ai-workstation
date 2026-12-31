#!/usr/bin/env bash
# 把本模块里的个人 AI 配置导入到这台 Mac（默认 $HOME，可用 AI_PROFILE_HOME 指定）。
# 用法：./scripts/install.sh [--dry-run] [--private <private.tsv>] [--backup-dir <目录>]
# 覆盖前备份到 ~/.ai-workstation/backups/<时间戳>/ai-profile/；ecc-* 资产由工程增强层负责，这里不碰。
set -euo pipefail
exec python3 "$(dirname "$0")/profile.py" install "$@"
