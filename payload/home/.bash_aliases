# ---- ls / eza ----
if command -v eza >/dev/null 2>&1; then
    alias ls='eza --color=auto --group-directories-first --icons=auto'
    alias l='eza -1 --color=auto --icons=auto'
    alias ll='eza -lh --color=auto --group-directories-first --icons=auto --git'
    alias la='eza -lah --color=auto --group-directories-first --icons=auto --git'
    alias lt='eza --tree --level=2 --color=auto --icons=auto'
else
    alias ls='ls --color=auto'
    alias ll='ls -lh'
    alias la='ls -A'
fi

# ---- cat / bat ----
if command -v bat >/dev/null 2>&1; then
    alias cat='bat --paging=never --style=plain'
    alias catn='bat --paging=never'
fi

# ---- 常用导航 / git / 工具 ----
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias gs='git status -sb'
alias gd='git diff'
alias gl='git log --oneline --decorate --graph -15'
alias ga='git add'
alias gc='git commit'
alias gp='git push'
alias sysmon='btop'
alias reload='exec bash'

# ---- yazi: 退出时同步当前目录 ----
if command -v yazi >/dev/null 2>&1; then
    y() {
        local tmp cwd
        tmp=$(mktemp -t yazi-cwd.XXXXXX)
        yazi "$@" --cwd-file="$tmp"
        if cwd=$(command cat -- "$tmp") && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
            builtin cd -- "$cwd"
        fi
        rm -f -- "$tmp"
    }
fi
alias lg='lazygit'
