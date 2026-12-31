#!/usr/bin/env bash
# AI Workstation · 一键备份本机配置到仓库（bootstrap.sh 的反向操作）
#
# 导出三块个人配置，全部做完安全检查后才算成功：
#   mac-setup   软件清单（Brewfile / 应用 / Node·npm·uv）+ dotfiles
#   ide-config  VSCode + OpenIDEA 配置
#   ai-profile  全局规则、全部 Skills、子代理、命令、OpenCode 个人设置、~/.agents 脚本与自测
#
# 用法：
#   ./export.sh                 # 全部导出
#   ./export.sh --only <模块>   # 只导出一个：mac-setup | ide-config | ai-profile
#   ./export.sh --commit        # 导出后自动 git add + commit（不 push）
#
# 导出后：git diff 检查 → git push

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ONLY=""
COMMIT=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --only) ONLY="${2:-}"; shift ;;
    --commit) COMMIT=1 ;;
    -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "未知参数：$1（用 --help 查看）" >&2; exit 2 ;;
  esac
  shift
done
case "$ONLY" in
  ""|mac-setup|ide-config|ai-profile) ;;
  *) echo "--only 只能是 mac-setup、ide-config 或 ai-profile" >&2; exit 2 ;;
esac

step() { printf '\n\033[1;36m━━ %s ━━\033[0m\n' "$*"; }
want() { [ -z "$ONLY" ] || [ "$ONLY" = "$1" ]; }

FAILED=()

if want mac-setup; then
  step "软件清单 + dotfiles（mac-setup）"
  bash "$ROOT/modules/mac-setup/scripts/export.sh" || FAILED+=(mac-setup)
fi

if want ide-config; then
  step "IDE 配置（ide-config）"
  bash "$ROOT/modules/ide-config/scripts/export.sh" || FAILED+=(ide-config)
fi

if want ai-profile; then
  step "个人 AI 配置（ai-profile）"
  bash "$ROOT/modules/ai-profile/scripts/export.sh" || FAILED+=(ai-profile)
fi

step "安全检查"
bash "$ROOT/scripts/check-secrets.sh" "$ROOT/modules/mac-setup" "$ROOT/modules/ide-config" "$ROOT/modules/ai-profile" \
  || FAILED+=(check-secrets)

if [ "${#FAILED[@]}" -gt 0 ]; then
  printf '\n\033[31m✗ 以下步骤失败：%s\033[0m\n' "${FAILED[*]}" >&2
  echo "处理后重跑 ./export.sh；失败的模块不会写入半成品。" >&2
  exit 1
fi

step "变更"
git -C "$ROOT" status --short -- modules/mac-setup modules/ide-config modules/ai-profile | sed -n '1,40p'
changed="$(git -C "$ROOT" status --porcelain -- modules/mac-setup modules/ide-config modules/ai-profile | wc -l | tr -d ' ')"
if [ "$changed" = "0" ]; then
  echo "没有变化，仓库已是本机最新状态。"
  exit 0
fi

if [ "$COMMIT" = "1" ]; then
  git -C "$ROOT" add modules/mac-setup modules/ide-config modules/ai-profile
  git -C "$ROOT" commit -m "chore: 同步本机配置快照" >/dev/null
  echo "已提交：$(git -C "$ROOT" log -1 --format='%h %s')；确认后执行 git push"
else
  echo "共 ${changed} 处变化。检查后执行："
  echo "  ./scripts/selftest.sh && git add modules && git commit -m 'chore: 同步本机配置快照' && git push"
fi
