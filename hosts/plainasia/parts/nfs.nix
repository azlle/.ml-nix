# hosts/plainasia/parts/nfs.nix

# necrofantasia (hosts/necrofantasia/parts/mounts.nix) からtank/mainへ
# 読み書きするための一般的なLANアクセス用。necrofantasiaのIPのみに限定し、
# NFSv4専用運用のためportmapper(111)は開けない。

{
  lan,
  lib,
  ...
}:
{
  services.nfs = {
    # NFSv4専用: v3/UDPを無効化し、idmapdのドメイン未設定警告も解消する
    # (necrofantasia側と同じ既定値 localdomain に揃えてUIDマッピングを維持)。
    settings.nfsd = {
      vers3 = false;
      vers4 = true;
      udp = false;
      tcp = true;
    };
    idmapd.settings.General.Domain = "localdomain";

    server = {
      enable = true;

      # When mounting nested ZFS datasets over NFS, each dataset must be exported separately.
      # See: https://github.com/openzfs/zfs/issues/8376
      exports = ''
        /tank/main           ${lan.necrofantasia}(rw,sync,no_subtree_check)
        /tank/main/creations ${lan.necrofantasia}(rw,sync,no_subtree_check)
        /tank/main/documents ${lan.necrofantasia}(rw,sync,no_subtree_check)
        /tank/main/misc      ${lan.necrofantasia}(rw,sync,no_subtree_check)
        /tank/main/music     ${lan.necrofantasia}(rw,sync,no_subtree_check)
        /tank/main/pictures  ${lan.necrofantasia}(rw,sync,no_subtree_check)
        /tank/main/videos    ${lan.necrofantasia}(rw,sync,no_subtree_check)
      '';
    };
  };

  # NFSv4のみなので portmapper(111) / statd を止める (nfs-server.service からは Wants のみ)。
  services.rpcbind.enable = lib.mkForce false;
  systemd.services = {
    rpc-statd.enable = lib.mkForce false;
    rpc-statd-notify.enable = lib.mkForce false;
  };

  networking.firewall.extraInputRules = ''
    ip saddr ${lan.necrofantasia} tcp dport 2049 accept
  '';
}
