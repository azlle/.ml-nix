# hosts/plainasia/parts/smb.nix
# 旧TrueNASの sharing_cifs_share を踏襲: tank/main (旧 data_pool/main) への
# 読み書き共有 "main" と読み取り専用共有 "main_ro"。SMBアクセス権を持つ
# ユーザーは旧環境では "shiki" (uid=1000) のみだったが、こちらでは同じ
# uid=1000 の "keine" で再現する (ACL/所有権はuid経由でそのまま継続する)。
#
# nixpkgsのsambaビルドには zfsacl VFSモジュールが含まれていない
# (Solaris/FreeBSD専用でLinuxには元々存在しないAPIに依存するため)。
# tank/main の acltype を nfsv4 から posix (POSIX ACL) に変更済みなので、
# Linux標準の acl_xattr VFSモジュールでACLがSMB経由でも正しく強制される。
{ config, ... }:
{
  # secret自体の値 (パスワード) が変わるだけではsmb-set-password.serviceの
  # ユニット定義は変化しないため、restartUnitsを明示しないとnixos-rebuild switch
  # では再起動がかからず、次の再起動までパスワードが古いままになる。
  sops.secrets."smb/keine".restartUnits = [ "smb-set-password.service" ];

  services.samba = {
    enable = true;
    # openFirewall は NetBIOS (137-139) も開けてしまうため無効にし、下で 445/tcp のみ許可する。
    openFirewall = false;
    # SMB3 over 445/tcp 専用運用のため、NetBIOS (nmbd) と AD 連携 (winbindd) は不要。
    nmbd.enable = false;
    winbindd.enable = false;
    settings = {
      global = {
        workgroup = "WORKGROUP";
        "server string" = "plainasia";
        security = "user";
        "server min protocol" = "SMB3_00";
        "smb ports" = "445";
        "disable netbios" = "yes";
        "aio read size" = 1;
        "aio write size" = 1;
        "use sendfile" = "yes";
        deadtime = 15;
        "load printers" = "no";
        printing = "bsd";
        "printcap name" = "/dev/null";
        "vfs objects" = "acl_xattr io_uring";
        "map acl inherit" = "yes";
      };
      main = {
        path = "/tank/main";
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "valid users" = "keine";
      };
      main_ro = {
        path = "/tank/main";
        browseable = "yes";
        "read only" = "yes";
        "guest ok" = "no";
        "valid users" = "keine";
      };
    };
  };

  networking.firewall.allowedTCPPorts = [ 445 ];

  # SMBは独自のパスワードDB (tdbsam) を持ち、Linuxログインパスワードとは
  # 別管理。switch/boot毎に冪等に同じパスワードを設定し直す (既存ユーザーへの
  # -a は単に更新として働く)。
  systemd.services.smb-set-password = {
    description = "Ensure keine's SMB password matches the sops secret";
    after = [ "samba-smbd.service" ];
    wants = [ "samba-smbd.service" ];
    wantedBy = [ "multi-user.target" ];
    path = [ config.services.samba.package ];
    serviceConfig.Type = "oneshot";
    script = ''
      set -euo pipefail
      password=$(cat ${config.sops.secrets."smb/keine".path})
      printf '%s\n%s\n' "$password" "$password" | smbpasswd -s -a -L keine
    '';
  };
}
