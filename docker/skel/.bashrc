# agentbox – standard-.bashrc (skapas bara om den inte redan fanns)
[ -f /etc/bash.bashrc ] && . /etc/bash.bashrc
export PATH="$HOME/.local/bin:$PATH"
export HISTSIZE=10000 HISTFILESIZE=20000
PS1='\[\e[1;32m\]agentbox\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]# '
alias ll='ls -alF --color=auto'
cd /workspace 2>/dev/null || true
