# modules/tweet2ss.nix
{
  delib,
  inputs,
  lib,
  ...
}:
delib.module {
  name = "tweet2ss";

  options = delib.moduleOptions {
    enable = delib.boolOption false;
    # services.tweet2ss.settings にそのまま渡す (項目と型は tweet2ss の nix/nixos-module.nix)。
    # 書かなかった項目は tweet2ss 側の既定値になる。
    settings = delib.attrsOfOption lib.types.anything { };
  };

  # imports は mkIf の中に置けないので、ifEnabled ではなく always に置き、中身だけを条件付きにする。
  nixos.always =
    { cfg, ... }:
    {
      imports = [
        inputs.tweet2ss.nixosModules.default
        (
          { config, ... }:
          let
            inherit (config.sops) placeholder;
          in
          lib.mkIf cfg.enable {
            # secret.yaml (modules/sops.nix の defaultSopsFile) の tweet2ss/* から、
            # .env と同じ形式のファイルを組み立てる。Nix store に入るのはプレースホルダーだけ。
            # systemd が root のまま読むので、所有者は既定の root:root 0400 のままでよい。
            sops.secrets = {
              "tweet2ss/x-bearer-token" = { };
              "tweet2ss/discord-webhook-url" = { };
            };
            sops.templates."tweet2ss.env" = {
              content = ''
                X_BEARER_TOKEN=${placeholder."tweet2ss/x-bearer-token"}
                DISCORD_WEBHOOK_URL=${placeholder."tweet2ss/discord-webhook-url"}
              '';
              # トークンなどが変わったら切り替え時に再起動する
              restartUnits = [ "tweet2ss.service" ];
            };

            services.tweet2ss = {
              enable = true;
              inherit (cfg) settings;
              environmentFile = config.sops.templates."tweet2ss.env".path;
            };
          }
        )
      ];
    };
}
