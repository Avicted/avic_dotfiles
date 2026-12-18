# Read by every zsh, including non-interactive ones (scripts, `zsh -c`).
export SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/ssh-agent.socket
export PATH="$HOME/.local/bin:$PATH"
