() {
  local -a ssh_keys=(
    asia2git
    deb2nix
    nix2git
    deb2git
    nix2nasu
    deb2nasu
    nix2nvr
    deb2nvr
  )

  local script_path="${(%):-%x}"
  local stamp=""
  if [[ -n "${XDG_RUNTIME_DIR:-}" && -d "${XDG_RUNTIME_DIR:-}" ]]; then
    stamp="$XDG_RUNTIME_DIR/keychain-loaded"
  fi

  # keychain only adopts a PID-less agent with --ssh-allow-forwarded;
  # pin the local socket so keys never go into a forwarded agent.
  if [[ -n "${XDG_RUNTIME_DIR:-}" && -S "$XDG_RUNTIME_DIR/ssh-agent" ]]; then
    export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent"
    unset SSH_AGENT_PID

    if [[ -n "$stamp" && -f "$stamp" \
       && ! "$XDG_RUNTIME_DIR/ssh-agent" -nt "$stamp" \
       && ! "$script_path" -nt "$stamp" ]]; then
      return 0
    fi

    if keychain --quiet add --ssh-allow-forwarded "${ssh_keys[@]}" && ssh-add -l &>/dev/null; then
      [[ -n "$stamp" ]] && : >| "$stamp"
    fi
  else
    local keychain_sh="$HOME/.keychain/${HOST%%.*}-sh"
    [[ -f "$keychain_sh" ]] && source "$keychain_sh"

    if [[ -n "$stamp" && -f "$stamp" \
       && -n "${SSH_AUTH_SOCK:-}" && -S "$SSH_AUTH_SOCK" \
       && -n "${SSH_AGENT_PID:-}" ]] && kill -0 "$SSH_AGENT_PID" 2>/dev/null \
       && [[ ! "$keychain_sh" -nt "$stamp" && ! "$script_path" -nt "$stamp" ]]; then
      return 0
    fi

    if ! ssh-add -l &>/dev/null || [[ -n "$stamp" && -f "$stamp" && "$script_path" -nt "$stamp" ]]; then
      keychain --quiet "${ssh_keys[@]}"
      [[ -f "$keychain_sh" ]] && source "$keychain_sh"
    fi

    if [[ -n "$stamp" ]] && ssh-add -l &>/dev/null; then
      : >| "$stamp"
    fi
  fi
}
