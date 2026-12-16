#!/usr/bin/env bash
# 从当前机器导出配置，刷新仓库 payload。
# 只导出可以公开 / 团队共享的部分；AGENTS.md 与 cli.json 保持人工维护。
#
# 用法：./export.sh

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${OPENCODE_SRC:-$HOME/.config/opencode}"
PAYLOAD="$ROOT/payload/opencode"

[ -d "$SRC" ] || { echo "找不到 $SRC" >&2; exit 1; }

echo "==> 导出血 Skills（跟随软链，跳过断链）"
rm -rf "$PAYLOAD/skills"
mkdir -p "$PAYLOAD/skills"
for d in "$SRC"/skills/*; do
  [ -e "$d" ] || continue
  name="$(basename "$d")"
  cp -RLp "$d" "$PAYLOAD/skills/" 2>/dev/null || {
    echo "  跳过（断链 / 不可读）：$name" >&2
  }
done

echo "==> 导出子代理（去掉写死的模型）"
rm -rf "$PAYLOAD/agents"
mkdir -p "$PAYLOAD/agents"
for f in "$SRC"/agents/*.md; do
  [ -f "$f" ] || continue
  awk '!/^model: /' "$f" > "$PAYLOAD/agents/$(basename "$f")"
done

echo "==> 写入默认模型"
python3 - "$SRC/opencode.json" "$PAYLOAD/model.default" <<'PY'
import json, pathlib, sys
src, dst = sys.argv[1], sys.argv[2]
d = json.loads(pathlib.Path(src).read_text())
model = d.get('model') or ''
if not model:
    raise SystemExit('当前 opencode.json 没有 model 字段')
pathlib.Path(dst).write_text(model + '\n')
print('model.default <-', model.split('#')[0])
PY

echo "==> 生成 opencode.json.template（去掉本机绝对路径）"
python3 - "$SRC/opencode.json" "$PAYLOAD/opencode.json.template" <<'PY'
import json, pathlib, sys
src, dst = sys.argv[1], sys.argv[2]
d = json.loads(pathlib.Path(src).read_text())
servers = (d.setdefault('mcp', {})).setdefault('servers', {})

if 'chrome-devtools' in servers:
    servers['chrome-devtools']['command'] = ['{{NPX}}', '-y', 'chrome-devtools-mcp@latest']
    servers['chrome-devtools'].pop('environment', None)

if 'magpie-image' in servers:
    servers['magpie-image']['command'] = ['{{MAGPIE_BIN}}', 'mcp', 'image']

for name in ('fetch', 'git'):
    if name in servers and servers[name].get('command'):
        servers[name]['command'] = ['{{UVX}}'] + servers[name]['command'][1:]

d['instructions'] = ['{{HOME}}/.config/opencode/AGENTS.local.md']

text = json.dumps(d, ensure_ascii=False, indent=2) + '\n'
if '/Users/' in text:
    raise SystemExit('模板里仍含 /Users/ 绝对路径，请检查 opencode.json 的 MCP 配置')
pathlib.Path(dst).write_text(text)
print('opencode.json.template 已更新')
PY

echo "==> 运行密钥扫描"
bash "$ROOT/scripts/check-secrets.sh" "$ROOT"

echo
echo "完成。提醒："
echo "  - AGENTS.md 是人工维护的团队版，export.sh 不会覆盖它。"
echo "  - 如果改了个人规则，请手动把通用部分合并进 payload/opencode/AGENTS.md。"
echo "  - 提交前跑：bash scripts/selftest.sh"
