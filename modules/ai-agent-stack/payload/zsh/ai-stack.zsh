# AI Agent Stack · shell 集成
# 由 bootstrap.sh 复制到 ~/.config/ai-agent-stack/ai-stack.zsh
# 只放 PATH 与轻量别名，不覆盖你已有的 ls / git / starship 配置。

export AI_STACK_HOME="${AI_STACK_HOME:-$HOME/.ai-agent-stack}"

# OpenCode 官方安装器默认放在 ~/.opencode/bin；uv / lark-cli / cua 在 ~/.local/bin
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
case ":$PATH:" in
  *":$HOME/.opencode/bin:"*) ;;
  *) export PATH="$HOME/.opencode/bin:$PATH" ;;
esac

# 常用别名
alias oc='opencode'
alias ocr='opencode run'
alias ocm='opencode models'
alias ocs='opencode service status'
alias ocmcp='opencode mcp list'
alias ai-verify='$AI_STACK_HOME/verify.sh'
alias ai-update='$AI_STACK_HOME/bootstrap.sh --config-only --yes'
