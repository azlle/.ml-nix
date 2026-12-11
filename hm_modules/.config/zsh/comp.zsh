() {
  setopt local_options no_monitor no_notify extended_glob
  local dump="${ZDOTDIR:-$HOME}/.zcompdump"
  autoload -Uz compinit

  if [[ ! -f "$dump" ]]; then
    compinit -i -d "$dump"
    {
      local ztmp="$dump.tmp.$$.zwc"
      if zcompile -R -- "$ztmp" "$dump"; then
        command mv -f -- "$ztmp" "$dump.zwc"
      else
        command rm -f -- "$ztmp"
      fi
    } </dev/null >/dev/null 2>&1 &!
  else
    compinit -C -d "$dump"

    if [[ -n "$dump"(#qNmh+24) ]]; then
      {
        command touch -- "$dump"
        local tmp="$dump.tmp.$$"
        autoload -Uz compinit
        if compinit -i -d "$tmp"; then
          command mv -f -- "$tmp" "$dump"
          local ztmp="$dump.tmp.$$.zwc"
          if zcompile -R -- "$ztmp" "$dump"; then
            command mv -f -- "$ztmp" "$dump.zwc"
          else
            command rm -f -- "$ztmp"
          fi
        else
          command rm -f -- "$tmp"
        fi
      } </dev/null >/dev/null 2>&1 &!
    elif [[ ! -r "$dump.zwc" || "$dump" -nt "$dump.zwc" ]]; then
      {
        local ztmp="$dump.tmp.$$.zwc"
        if zcompile -R -- "$ztmp" "$dump"; then
          command mv -f -- "$ztmp" "$dump.zwc"
        else
          command rm -f -- "$ztmp"
        fi
      } </dev/null >/dev/null 2>&1 &!
    fi
  fi
}

zstyle ':completion:*' group-name ''
zstyle ':completion:*' verbose yes
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

zstyle ':completion:*:descriptions' format $'\e[33m[ %d ]\e[m'
zstyle ':completion:*:warnings'     format $'\e[31m[ no matches ]\e[m'

zstyle ':completion:*' menu select
zstyle ':completion:*' completer _expand _complete _match _prefix _approximate _list _history
zstyle ':completion:*' matcher-list "" 'm:{a-z}={A-Z}' 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=* l:|=*'

zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path ~/.zsh/cache

zstyle ':fzf-tab:complete:cd:*' fzf-preview "eza -1 --color=always $realpath"
zstyle ':fzf-tab:*' switch-group "<" ">"
