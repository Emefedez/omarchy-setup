#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='\[\e[1;32m\]\u\[\e[0;37m\]@\[\e[1;36m\]\h \[\e[1;34m\]\w\[\e[0m\]\n\[\e[1;35m\]\$\[\e[0m\] '

# Compact interactive welcome and Apple Spanish ISO key reference.
alias keys='vim -R -n -c "syntax on" -c "set filetype=markdown" -c "nnoremap <buffer> q :q<CR>" "$HOME/.local/share/keyboard/es-apple-specials.md"'
alias configs='vim -R -n -c "syntax on" -c "set filetype=markdown" -c "nnoremap <buffer> q :q<CR>" "$HOME/.local/share/omarchy/configs-guide.md"'

if [[ -t 1 && -z ${KEYS_WELCOME_SHOWN:-} ]]; then
    export KEYS_WELCOME_SHOWN=1
    read -r terminal_count < <(pgrep -u "$UID" -x 'alacritty|foot|footclient|kitty|ghostty|wezterm-gui|konsole|gnome-terminal-|xfce4-terminal|xterm' | wc -l)
    printf 'Welcome back, %s. Terminal processes: %s.\n' "$USER" "$terminal_count"
    printf 'Tip: \033[1;36mkeys\033[0m for symbols; \033[1;36mconfigs\033[0m for Omarchy settings (q to close).\n\n'
fi

if [[ -r "$HOME/.local/share/kali-terminal/host-fallback.bash" ]]; then
    source "$HOME/.local/share/kali-terminal/host-fallback.bash"
fi

force_color_prompt=yes
[[ -r "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

[[ -r "$HOME/.local/share/../bin/env" ]] && . "$HOME/.local/share/../bin/env"

# Tab completion for commands' options and arguments (git, pacman, systemctl, ...).
if [[ ! -v BASH_COMPLETION_VERSINFO && -r /usr/share/bash-completion/bash_completion ]]; then
    source /usr/share/bash-completion/bash_completion
fi

# Fish-style highlighting and suggestions, for interactive terminal sessions.
if [[ -t 0 && -t 1 && ${TERM:-dumb} != dumb && -z ${BLE_VERSION:-} && -r "$HOME/.local/share/blesh/ble.sh" ]]; then
    if source -- "$HOME/.local/share/blesh/ble.sh"; then
        ble-face -s command_builtin fg=10
        ble-face -s command_file fg=10
        ble-face -s command_alias fg=14
        ble-face -s syntax_error fg=9,bold
        ble-face -s syntax_quoted fg=11
        ble-face -s auto_complete fg=8
        # Enter always runs the buffer (no multiline-insert mode after multi-line pastes).
        ble-bind -m emacs -f RET accept-line
        ble-bind -m emacs -f C-m accept-line
    fi
fi

# Machine-local settings and secrets (not in git; written by omarchy-setup).
[[ -r ~/.bashrc.local ]] && source ~/.bashrc.local
