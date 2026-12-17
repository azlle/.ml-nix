# hosts/plainasia/default.nix
{ delib, inputs, ... }:

delib.host {
  name = "plainasia";

  useHomeManagerModule = true;
  homeManagerUser = "keine";
  homeManagerSystem = "x86_64-linux";
  wsl = false;
  stateVersion = "25.05";
  type = "server";

  myconfig.containers.enable = true;
  # Forgejo も necrofantasia (ノートPC、常時起動ではない) からこちらに移した。
  # cloudflared/nextcloud/forgejo が全部同居する。

  myconfig.tweet2ss = {
    enable = true;
    settings = {
      userId = "1338444505523998720"; # @manatsu_SS
      hashtag = "SummerSweet";
      dailyPostLimit = 10; # 1日に X API から取得するポスト数の上限 ($0.005/件)
      accentColor = "#e67e22";
      emoji = {
        verified = "☑️";
        reply = "<a:ejiAmaMemo:1282302894565097493>";
        repost = "<a:ejiAmaDance:1114777054987173949>";
        like = "<a:ejiAmaLove:1164947949848100904>";
        view = "<:IngFace_icon:1265284797748478055>";
      };
    };
  };

  nixos.imports = [
    ./parts/hardware-configuration.nix
    ./parts/disko.nix
    ./parts/boot.nix
    ./parts/networking.nix
    ./parts/smb.nix
    ./parts/nfs.nix
    ./parts/alerts.nix
    ./parts/fancontrol.nix
    ./parts/ups.nix
    ./parts/music.nix
  ];

  home = _: {
    _module.args = { inherit inputs; };
  };
}
