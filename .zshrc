#
# ~/.zshrc
#

# --- Dotfiles bare repo ---
alias dotfiles='git --git-dir=$HOME/.dotfiles/ --work-tree=$HOME'

# --- Historial ---
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=20000
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_REDUCE_BLANKS
setopt SHARE_HISTORY
setopt APPEND_HISTORY

# --- Opciones de shell ---
setopt CORRECT
setopt INTERACTIVE_COMMENTS
setopt NO_BEEP

# --- Completado avanzado ---
autoload -Uz compinit
compinit

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{yellow}-- %d --%f'

# --- PATH ---
export PATH="$HOME/.local/bin:$PATH"
# adb del SDK de Android Studio primero: una sola versión de adb para terminal, scrcpy y el IDE
[[ -d $HOME/Android/Sdk/platform-tools ]] && export PATH="$HOME/Android/Sdk/platform-tools:$PATH"
export EDITOR=nvim
export VISUAL=nvim

# --- JDK (Gradle/Android): el más nuevo que haya bajado Gradle, si hay alguno ---
() { local jdks=( $HOME/.gradle/jdks/*(N/nOn) ); (( $#jdks )) && export JAVA_HOME=$jdks[1] }

# --- Claude Code ---
export CLAUDE_CODE_NO_FLICKER=1

# --- Aliases ---
alias ls='ls --color=auto'
alias ll='ls -lah --color=auto'
alias la='ls -A --color=auto'
alias grep='grep --color=auto'
alias diff='diff --color=auto'
alias ip='ip -color=auto'
alias ..='cd ..'
alias ...='cd ../..'
alias mkdir='mkdir -pv'

# Fastfetch
command -v fastfetch &>/dev/null && fastfetch

# --- Starship ---
eval "$(starship init zsh)"

# --- Plugins ---
[[ -f /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]] && \
    source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh

[[ -f /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] && \
    source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

# --- fzf ---
command -v fzf &>/dev/null && source <(fzf --zsh)

# --- Atajos de teclado ---
bindkey -e
bindkey '^[[A' history-search-backward
bindkey '^[[B' history-search-forward
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[[3~' delete-char

# opencode
[[ -d $HOME/.opencode/bin ]] && export PATH="$HOME/.opencode/bin:$PATH"

# --- Zephyr workspaces ---
# Activa el .venv más cercano subiendo desde $PWD. Se detiene en ~/git (no lo revisa ni sube más).
# Si hay un .west/config junto al .venv o un nivel más arriba, exporta ZEPHYR_BASE.
zenv() {
    local dir="$PWD"
    local stop_dir="$HOME/git"
    local venv_path=""

    while [[ "$dir" != "/" ]]; do
        [[ "$dir" == "$stop_dir" ]] && break
        if [[ -f "$dir/.venv/bin/activate" ]]; then
            venv_path="$dir/.venv"
            break
        fi
        dir="${dir:h}"
    done

    if [[ -n "$venv_path" ]]; then
        source "$venv_path/bin/activate"

        local workspace_root="${venv_path:h}"
        local west_config=""
        if [[ -f "$workspace_root/.west/config" ]]; then
            west_config="$workspace_root/.west/config"
        elif [[ -f "${workspace_root:h}/.west/config" ]]; then
            west_config="${workspace_root:h}/.west/config"
            workspace_root="${workspace_root:h}"
        fi

        if [[ -n "$west_config" ]]; then
            local zbase
            zbase=$(grep -m1 '^\s*base\s*=' "$west_config" | sed 's/.*=\s*//')
            [[ -n "$zbase" ]] && export ZEPHYR_BASE="$workspace_root/$zbase"
        fi

        echo "venv activo: ${${venv_path:h}:t}"
    else
        echo "zenv: no se encontró .venv (sin cruzar $stop_dir)" >&2
        return 1
    fi
}


# BEGIN opam configuration
# This is useful if you're using opam as it adds:
#   - the correct directories to the PATH
#   - auto-completion for the opam binary
# This section can be safely removed at any time if needed.
[[ ! -r "$HOME/.opam/opam-init/init.zsh" ]] || source "$HOME/.opam/opam-init/init.zsh" > /dev/null 2> /dev/null
# END opam configuration

# --- Herramientas que solo existen en algunas máquinas: se agregan si están ---
[[ -d /opt/ba2-toolchain/bin ]] && export PATH="$PATH:/opt/ba2-toolchain/bin"

# bossac del Zephyr SDK más nuevo instalado en ~ (si hay alguno)
() { local sdks=( $HOME/zephyr-sdk-*(N/nOn) ); (( $#sdks )) && alias bossac="$sdks[1]/sysroots/x86_64-pokysdk-linux/usr/bin/bossac" }

# yazi: `y` lo abre y, al salir con `q`, deja esta terminal en la carpeta donde estabas dentro de yazi.
# (`Q` sale sin cambiar de carpeta.) Para quedarte en ella, no usar `yazi` a secas.
if (( $+commands[yazi] )); then
  function y() {
    local tmp cwd
    tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
    command yazi "$@" --cwd-file="$tmp"
    IFS= read -r -d '' cwd < "$tmp"
    [[ -n "$cwd" && "$cwd" != "$PWD" ]] && builtin cd -- "$cwd"
    rm -f -- "$tmp"
  }
fi
