#!/usr/bin/env bash
# 安装后 / 日常健康检查
# 用法：./verify.sh [--static] [--deep]
#   --static  只检查配置文件与结构（不依赖已安装的 CLI）
#   --deep    额外检查 OpenCode 服务、MCP 连接、账号登录状态

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=lib/terminal.sh
source "$SCRIPT_DIR/lib/terminal.sh"

STATIC=0
DEEP=0
for arg in "$@"; do
  case "$arg" in
    --static) STATIC=1 ;;
    --deep) DEEP=1 ;;
    -h|--help)
      echo "用法：./verify.sh [--static] [--deep]"; exit 0 ;;
    *) die "未知参数：$arg" ;;
  esac
done

OPENCODE_DIR="$TARGET_HOME/.config/opencode"
PASS=0
WARN=0
FAIL=0

pass()  { PASS=$((PASS + 1)); printf '%s\n' "${GREEN}✓${NC} $*"; }
warn_check() { WARN=$((WARN + 1)); printf '%s\n' "${YELLOW}!${NC} $*"; }
fail_check() { FAIL=$((FAIL + 1)); printf '%s\n' "${RED}✗${NC} $*"; }

json_valid() {
  local file="$1"
  [ -f "$file" ] || return 1
  if have python3; then
    python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$file" >/dev/null 2>&1
  elif have jq; then
    jq empty "$file" >/dev/null 2>&1
  else
    return 1
  fi
}

json_len() {
  local file="$1"
  local expr="$2"
  if have python3; then
    python3 - "$file" "$expr" <<'PY' 2>/dev/null
import json, sys
path, expr = sys.argv[1], sys.argv[2]
with open(path) as f:
    data = json.load(f)
cur = data
for part in expr.split('.'):
    if part and isinstance(cur, dict):
        cur = cur.get(part)
print(len(cur) if cur else 0)
PY
  else
    echo 0
  fi
}

check_cmd() {
  local name="$1"
  local required="${2:-warn}"
  if have "$name"; then
    pass "$name: $(command -v "$name")"
  elif [ "$required" = "fail" ]; then
    fail_check "$name 未安装"
  else
    warn_check "$name 未安装（可选）"
  fi
}

echo "${BOLD}AI Agent Stack 验证${NC}"
echo "目标 HOME: $TARGET_HOME"
echo "配置目录: $OPENCODE_DIR"
[ "$STATIC" = "1" ] && echo "模式: static（只查配置）" || echo "模式: full"
echo

# ---------- 配置文件 ----------
if [ -f "$OPENCODE_DIR/AGENTS.md" ]; then
  pass "AGENTS.md 存在"
  for marker in "交付铁律" "安全红线" "OpenCode V2" "Lessons"; do
    if grep -q "$marker" "$OPENCODE_DIR/AGENTS.md"; then
      pass "AGENTS.md 含「$marker」"
    else
      fail_check "AGENTS.md 缺少「$marker」"
    fi
  done
  if grep -q "Skills" "$OPENCODE_DIR/AGENTS.md" && grep -q "路由" "$OPENCODE_DIR/AGENTS.md"; then
    pass "AGENTS.md 含 Skills 路由"
  else
    fail_check "AGENTS.md 缺少 Skills 路由"
  fi
else
  fail_check "缺少 $OPENCODE_DIR/AGENTS.md"
fi

if [ -f "$OPENCODE_DIR/AGENTS.local.md" ]; then
  pass "AGENTS.local.md 存在（个人偏好）"
else
  warn_check "缺少 AGENTS.local.md（可从 example 复制）"
fi

if [ -f "$OPENCODE_DIR/opencode.json" ]; then
  if json_valid "$OPENCODE_DIR/opencode.json"; then
    pass "opencode.json 是合法 JSON"
  else
    fail_check "opencode.json 不是合法 JSON"
  fi
  mcp_count="$(json_len "$OPENCODE_DIR/opencode.json" "mcp.servers")"
  if [ "${mcp_count:-0}" -ge 4 ] 2>/dev/null; then
    pass "MCP servers: $mcp_count 个"
  else
    fail_check "MCP servers 数量异常：${mcp_count:-0}"
  fi
else
  fail_check "缺少 $OPENCODE_DIR/opencode.json"
fi

if [ -f "$OPENCODE_DIR/cli.json" ]; then
  if json_valid "$OPENCODE_DIR/cli.json"; then
    pass "cli.json 是合法 JSON"
  else
    fail_check "cli.json 不是合法 JSON"
  fi
else
  warn_check "缺少 cli.json（不影响启动）"
fi

skills_count="$(find "$OPENCODE_DIR/skills" -name SKILL.md 2>/dev/null | wc -l | tr -d ' ' || true)"
agents_count="$(find "$OPENCODE_DIR/agents" -name '*.md' 2>/dev/null | wc -l | tr -d ' ' || true)"
[ "${skills_count:-0}" -ge 50 ] 2>/dev/null && pass "Skills: $skills_count 个" || fail_check "Skills 数量不足：${skills_count:-0}（期望 >= 50）"
[ "${agents_count:-0}" -ge 10 ] 2>/dev/null && pass "子代理: $agents_count 个" || fail_check "子代理数量不足：${agents_count:-0}（期望 >= 10）"

# ---------- 跨 Agent 软链 ----------
check_link() {
  local link="$1"
  local expected="$2"
  if [ -L "$link" ] && [ "$(readlink "$link")" = "$expected" ]; then
    pass "软链: $link -> $expected"
  elif [ -e "$link" ]; then
    warn_check "$link 存在但不是指向 $expected 的软链"
  else
    fail_check "缺少软链: $link"
  fi
}
check_link "$TARGET_HOME/.agents/AGENTS.md" "$OPENCODE_DIR/AGENTS.md"
check_link "$TARGET_HOME/.agents/skills" "$OPENCODE_DIR/skills"

if grep -qF "# >>> ai-agent-stack >>>" "$TARGET_HOME/.zshrc" 2>/dev/null; then
  pass ".zshrc 含 ai-agent-stack 集成"
else
  warn_check ".zshrc 未找到 ai-agent-stack 集成"
fi

# ---------- 凭据扫描 ----------
if [ -x "$SCRIPT_DIR/scripts/check-secrets.sh" ] || [ -f "$SCRIPT_DIR/scripts/check-secrets.sh" ]; then
  if bash "$SCRIPT_DIR/scripts/check-secrets.sh" "$OPENCODE_DIR" >/dev/null 2>&1; then
    pass "配置目录未发现常见密钥"
  else
    fail_check "配置目录疑似包含密钥，请运行 scripts/check-secrets.sh 查看"
  fi
fi

# ---------- CLI 工具 ----------
if [ "$STATIC" = "1" ]; then
  echo
  echo "${DIM}static 模式：跳过 CLI / 服务检查${NC}"
else
  echo
  info "CLI 与运行时"
  check_cmd opencode fail
  check_cmd git fail
  check_cmd gh warn
  check_cmd jq warn
  check_cmd node warn
  check_cmd npm warn
  check_cmd uv warn
  check_cmd lark-cli warn
  check_cmd orca warn
  check_cmd ego-browser warn
  check_cmd cua-driver warn

  echo
  info "终端 / 控制台（可选）"
  verify_terminal_stack

  if [ -d "/Applications/magpie.app" ]; then
    pass "Magpie 已安装"
  else
    warn_check "Magpie 未安装（模型网关；用 --full 安装）"
  fi

  if curl -fsS --max-time 3 http://127.0.0.1:3425/v1/models >/dev/null 2>&1; then
    pass "Magpie 网关 127.0.0.1:3425 可访问"
  else
    warn_check "Magpie 网关不可访问（打开 Magpie 并登录后再试）"
  fi

  if have gh; then
    if gh auth status >/dev/null 2>&1; then
      pass "GitHub CLI 已登录"
    else
      warn_check "GitHub CLI 未登录；运行 gh auth login"
    fi
  fi

  if [ "$DEEP" = "1" ]; then
    info "深度检查"
    if have opencode; then
      if run_with_timeout 10 opencode service status >/dev/null 2>&1; then
        pass "OpenCode 后台服务正常"
      else
        warn_check "OpenCode 后台服务未就绪；运行 opencode service restart"
      fi
      if run_with_timeout 20 opencode mcp list >/dev/null 2>&1; then
        pass "opencode mcp list 可执行"
      else
        warn_check "opencode mcp list 失败；检查 MCP 配置"
      fi
    fi
    if have lark-cli; then
      if run_with_timeout 10 lark-cli auth status >/dev/null 2>&1; then
        pass "飞书 CLI 已登录"
      else
        warn_check "飞书 CLI 未登录；运行 lark-cli auth login"
      fi
    fi
    if have orca; then
      if run_with_timeout 10 orca status >/dev/null 2>&1; then
        pass "Orca 运行时正常"
      else
        warn_check "Orca 运行时未就绪；打开 Orca 后重试"
      fi
    fi
  fi
fi

echo
printf '%s\n' "${BOLD}结果：${GREEN}PASS $PASS${NC}  ${YELLOW}WARN $WARN${NC}  ${RED}FAIL $FAIL${NC}"
if [ "$FAIL" -gt 0 ]; then
  echo "${RED}有失败项，请按上面提示修复。${NC}"
  exit 1
fi
echo "${GREEN}配置与安装检查通过。${NC}"
exit 0
