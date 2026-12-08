export PATH="$PATH:$HOME/go/bin:$HOME/.cargo/bin:$HOME/.local/bin"
eval "$(starship init bash)"

eval "$(zoxide init bash --cmd cd)"

source $HOME/.config/fzf/fzf-bash-completion.sh

eval "$(mise activate bash)"

# Keep Claude config (and .claude.json) inside the mounted directory
export CLAUDE_CONFIG_DIR="$HOME/.claude"

# Compose passes an empty ANTHROPIC_API_KEY when .env has none; an empty value
# would shadow the subscription login.
[ -z "$ANTHROPIC_API_KEY" ] && unset ANTHROPIC_API_KEY

bind -x '"\t": fzf_bash_completion'

if [ -n "$SSH_TTY" ]; then
    fastfetch
fi
