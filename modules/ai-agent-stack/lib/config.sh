#!/usr/bin/env bash
# 部署配置：OpenCode 全局配置、Skills、子代理、跨 Agent 软链、zsh 集成。

deploy_config() {
  step "5/5 部署配置"
  local opencode_dir="$TARGET_HOME/.config/opencode"
  local payload="$REPO_ROOT/payload/opencode"

  if [ "$DRY_RUN" != "1" ]; then
    mkdir -p "$opencode_dir"
  fi

  # 1) 规则与 CLI 配置
  install_file "$payload/AGENTS.md" "$opencode_dir/AGENTS.md" 644
  install_file "$payload/cli.json" "$opencode_dir/cli.json" 644
  if [ ! -f "$opencode_dir/AGENTS.local.md" ]; then
    install_file "$payload/AGENTS.local.example.md" "$opencode_dir/AGENTS.local.md" 600
    warn "已生成 $opencode_dir/AGENTS.local.md，请填写你的个人信息（不会提交）"
  else
    dim "保留已有 AGENTS.local.md"
  fi

  # 2) 渲染 opencode.json
  local npx_bin uvx_bin magpie_bin model
  npx_bin="$(command -v npx 2>/dev/null || echo npx)"
  uvx_bin="$(command -v uvx 2>/dev/null || echo uvx)"
  magpie_bin="/Applications/magpie.app/Contents/MacOS/magpie"
  [ -x "$magpie_bin" ] || magpie_bin="magpie"
  model="${AI_STACK_MODEL:-}"
  if [ -z "$model" ] && [ -f "$payload/model.default" ]; then
    model="$(head -1 "$payload/model.default")"
  fi
  [ -n "$model" ] || model="magpie/auto/gpt-6-luna#max"

  render_template "$payload/opencode.json.template" "$opencode_dir/opencode.json" \
    HOME "$TARGET_HOME" \
    NPX "$npx_bin" \
    UVX "$uvx_bin" \
    MAGPIE_BIN "$magpie_bin" \
    MODEL "$model"
  ok "opencode.json 已生成（model: $model）"

  # 3) 子代理与 Skills
  install_dir_merge "$payload/agents" "$opencode_dir/agents"
  install_dir_merge "$payload/skills" "$opencode_dir/skills"
  ok "子代理: $(find "$opencode_dir/agents" -name '*.md' 2>/dev/null | wc -l | tr -d ' ') 个"
  ok "Skills: $(find "$opencode_dir/skills" -name 'SKILL.md' 2>/dev/null | wc -l | tr -d ' ') 个"

  # 4) 跨 Agent 共享：规则与 Skills 全部软链到 OpenCode
  install_agent_links "$opencode_dir"

  # 5) shell 集成
  install_zsh_integration
}

install_agent_links() {
  local opencode_dir="$1"
  local rules="$opencode_dir/AGENTS.md"
  local skills="$opencode_dir/skills"

  # 规则文件
  link_path "$rules" "$TARGET_HOME/.agents/AGENTS.md"
  link_path "$rules" "$TARGET_HOME/.claude/CLAUDE.md"
  link_path "$rules" "$TARGET_HOME/.codex/AGENTS.md"
  link_path "$rules" "$TARGET_HOME/.gemini/GEMINI.md"
  link_path "$rules" "$TARGET_HOME/.grok/AGENTS.md"
  link_path "$rules" "$TARGET_HOME/.commandcode/AGENTS.md"
  link_path "$rules" "$TARGET_HOME/.kiro/steering/AGENTS.md"
  link_path "$rules" "$TARGET_HOME/.copilot/copilot-instructions.md"

  # Skills 目录
  link_path "$skills" "$TARGET_HOME/.agents/skills"
  link_path "$skills" "$TARGET_HOME/.claude/skills"
  link_path "$skills" "$TARGET_HOME/.codex/skills"
  link_path "$skills" "$TARGET_HOME/.gemini/skills"
  link_path "$skills" "$TARGET_HOME/.grok/skills"
  link_path "$skills" "$TARGET_HOME/.commandcode/skills"
  link_path "$skills" "$TARGET_HOME/.kiro/skills"

  ok "跨 Agent 规则 / Skills 软链完成"
}

install_zsh_integration() {
  install_file "$REPO_ROOT/payload/zsh/ai-stack.zsh" \
    "$TARGET_HOME/.config/ai-agent-stack/ai-stack.zsh" 644

  write_block "$TARGET_HOME/.zshrc" \
    "# >>> ai-agent-stack >>>" \
    "# <<< ai-agent-stack <<<" \
    '[ -f "$HOME/.config/ai-agent-stack/ai-stack.zsh" ] && . "$HOME/.config/ai-agent-stack/ai-stack.zsh"'

  ok "zsh 集成已写入 $TARGET_HOME/.zshrc"
}

print_next_steps() {
  step "下一步"
  cat <<EOF
1. 让 PATH 生效：
   source "$TARGET_HOME/.zshrc"    # 或新开一个终端

2. 填写个人偏好（不会提交）：
   $TARGET_HOME/.config/opencode/AGENTS.local.md

3. 启动 OpenCode：
   opencode
   首次进入后按提示连接模型；本仓库默认走 Magpie 本地网关。

4. 可选：登录飞书 CLI
   lark-cli auth login

5. 可选：启动 Orca
   open /Applications
   orca open

6. 可选：补齐终端环境（Zsh / Starship / eza / bat / fzf）
   "$REPO_ROOT/bootstrap.sh" --with-terminal --yes
   配置文件：~/.zshrc / ~/.config/starship.toml（原文件会先备份）

6. 自检：
   "$REPO_ROOT/verify.sh"
   "$REPO_ROOT/scripts/selftest.sh"

备份目录：$BACKUP_DIR
EOF
}
