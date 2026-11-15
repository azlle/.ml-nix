#!/usr/bin/env bash
# scripts/nix-setup.sh
# Debian系 (WSL含む) に Nix を入れ、.ml-nix の Home Manager 構成を適用する。
#
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/Azlle/.ml-nix/main/scripts/nix-setup.sh)"
#
# 途中で失敗しても再実行できるよう、済んでいるステップはスキップする。
# 環境変数で上書き可能:
#   ML_NIX_HOST  適用する homeConfigurations のホスト名 (既定: sumizomenosakura)
#   ML_NIX_DIR   clone 先 (既定: ~/.ml-nix)
set -euo pipefail

host="${ML_NIX_HOST:-sumizomenosakura}"
repoDir="${ML_NIX_DIR:-$HOME/.ml-nix}"
repoUrl="https://github.com/Azlle/.ml-nix.git"
# modules/sops.nix の ageKeyFile と揃えること
ageKeyFile="/var/lib/sops-nix/age-${host}"
nixDaemonProfile="/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh"

step() { printf '\n==> %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
die() {
  printf 'Error: %s\n' "$1" >&2
  shift
  for line in "$@"; do printf '       %s\n' "$line" >&2; done
  exit 1
}

# ---------------------------------------------------------------------------
# 1. 事前チェック (何も変更する前に、足りないものを全部ここで弾く)
# ---------------------------------------------------------------------------
preflight() {
  step "Preflight checks (host: ${host}, user: ${USER})"

  [ "$(id -u)" -ne 0 ] || die "run this script as your normal user, not root."

  for cmd in curl git xz ssh-agent ssh-add; do
    command -v "$cmd" > /dev/null ||
      die "'$cmd' not found." "sudo apt update && sudo apt install -y curl xz-utils git openssh-client"
  done

  # nix-installer は systemd 経由で nix-daemon を起動する。WSL では既定で無効なことがある。
  [ -d /run/systemd/system ] ||
    die "systemd is not running." \
      "On WSL, add the following to /etc/wsl.conf, run 'wsl --shutdown' and retry:" \
      "  [boot]" \
      "  systemd=true"

  [ -s "$ageKeyFile" ] ||
    die "age key not found (or empty) at ${ageKeyFile}." \
      "Copy it there (e.g. from Bitwarden) before running this script."
  # home-manager の sops-nix はユーザー権限で復号するので、本人が読めないと黙って失敗する
  [ -r "$ageKeyFile" ] ||
    die "age key at ${ageKeyFile} isn't readable by ${USER}." \
      "sudo chown ${USER}: ${ageKeyFile} && sudo chmod 600 ${ageKeyFile}"

  # ml-secrets (git+ssh) の取得に使う
  shopt -s nullglob
  sshKeys=("$HOME"/.ssh/*2git)
  shopt -u nullglob
  [ ${#sshKeys[@]} -gt 0 ] ||
    die "no SSH key matching *2git found under ${HOME}/.ssh." \
      "Copy it there (e.g. from Bitwarden) before running this script."

  sudo -v
}

# ---------------------------------------------------------------------------
# 2. Nix のインストール
# ---------------------------------------------------------------------------
install_nix() {
  step "Installing Nix"
  if [ -e "$nixDaemonProfile" ]; then
    info "Nix is already installed, skipping."
  else
    curl --proto '=https' --tlsv1.2 -sSfL https://artifacts.nixos.org/nix-installer | sh -s -- install \
      --no-confirm \
      --enable-flakes \
      --extra-conf "trusted-users = root ${USER}" \
      --extra-conf "auto-optimise-store = true" \
      --extra-conf "sandbox-fallback = false"
  fi

  # nix-daemon.sh は未定義変数を参照するので nounset を一時的に外す
  set +u
  # shellcheck source=/dev/null
  . "$nixDaemonProfile"
  set -u
  command -v nix > /dev/null || die "nix is not on PATH after sourcing ${nixDaemonProfile}."
}

# ---------------------------------------------------------------------------
# 3. リポジトリの clone
# ---------------------------------------------------------------------------
clone_repo() {
  step "Cloning ${repoUrl} into ${repoDir}"
  if [ -d "$repoDir/.git" ]; then
    info "Already cloned, skipping."
  elif [ -e "$repoDir" ]; then
    die "${repoDir} exists but is not a git repository." "Move it away and retry."
  else
    git clone "$repoUrl" "$repoDir"
  fi
}

# ---------------------------------------------------------------------------
# 4. Home Manager 構成の適用
# ---------------------------------------------------------------------------
start_ssh_agent() {
  step "Starting ssh-agent with *2git key(s)"
  eval "$(ssh-agent -s)" > /dev/null
  trap 'ssh-agent -k > /dev/null 2>&1 || true' EXIT
  for key in "${sshKeys[@]}"; do
    chmod 600 "$key"
    ssh-add "$key"
  done
  # 新環境では known_hosts が空なので、github.com のホスト鍵確認で止まらないようにする
  export GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=accept-new"
}

# flake.nix の nixConfig を唯一の情報源にする (キャッシュの URL / 鍵をここに重複させない)
flake_config() {
  nix eval --raw --file "$repoDir/flake.nix" "nixConfig.$1" --apply 'builtins.concatStringsSep " "'
}

apply_home_manager() {
  step "Applying Home Manager configuration ${USER}@${host}"
  nix shell nixpkgs#nh -c nh home switch "$repoDir" \
    -c "${USER}@${host}" \
    --option extra-substituters "$(flake_config extra-substituters)" \
    --option extra-trusted-public-keys "$(flake_config extra-trusted-public-keys)"
}

# ---------------------------------------------------------------------------
# 5. 仕上げ
# ---------------------------------------------------------------------------
set_login_shell() {
  step "Setting zsh as the login shell"
  local zshPath=""
  for candidate in "$HOME/.nix-profile/bin/zsh" "$HOME/.local/state/nix/profiles/home-manager/home-path/bin/zsh"; do
    if [ -x "$candidate" ]; then
      zshPath="$candidate"
      break
    fi
  done
  [ -n "$zshPath" ] || die "zsh not found in the Home Manager profile."

  grep -qxF "$zshPath" /etc/shells || echo "$zshPath" | sudo tee -a /etc/shells > /dev/null
  if [ "$(getent passwd "$USER" | cut -d: -f7)" = "$zshPath" ]; then
    info "Already set, skipping."
  else
    sudo usermod -s "$zshPath" "$USER"
  fi
}

# bootstrap 用に apt で入れたものは Nix 側で提供されるので外す
cleanup_apt() {
  step "Removing bootstrap apt packages"
  sudo apt-get purge -y curl xz-utils git
  sudo apt-get autoremove -y
}

main() {
  preflight
  install_nix
  clone_repo
  start_ssh_agent
  apply_home_manager
  set_login_shell
  cleanup_apt

  step "Setup complete!"
  info "Log out and back in for the zsh login shell to take effect."
}

main "$@"
