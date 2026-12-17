# hosts/plainasia/parts/music.nix
# Navidrome (Subsonic API, client: Symfonium). Tailscale only.
# Runs as keine because /tank/main/music is keine-only (0700, no group/other ACL);
# the module's sandbox bind-mounts MusicFolder read-only, so it sees nothing else.
{ config, lib, ... }:
{
  services.navidrome = {
    enable = true;
    user = "keine";
    group = "users";
    settings = {
      Address = "0.0.0.0";
      Port = 4533;
      MusicFolder = "/tank/main/music";
      # Stock ffmpeg commands are kept (libopus defaults are already VBR/audio),
      # so upstream migrations keep updating them. Bitrates are set in the client
      # (Symfonium: raw on Wi-Fi, opus 128k on mobile; keep its MP3 toggle off).
      # Don't force transcoding per player in the web UI: it overrides Wi-Fi raw.
      DefaultDownsamplingFormat = "opus";
      EnableTranscodingConfig = false;
      AutoTranscodeDownload = false;
      # Cache lives on rpool/system/var, which sanoid snapshots daily.
      TranscodingCacheSize = "1GB";
      # No limiter: it forces cancellation, so ffmpeg stops filling the cache.
      Transcoding = {
        MaxConcurrent = 0;
        MaxConcurrentPerUser = 0;
        EnableCancellation = false;
      };
      EnableReplayGain = true;
    };
  };

  # The module's tmpfiles rule would create MusicFolder before tank is imported,
  # and the service doesn't wait for the mount; same trap as forgejo.nix.
  systemd.tmpfiles.settings.navidromeDirs.${config.services.navidrome.settings.MusicFolder} =
    lib.mkForce { };
  systemd.services.navidrome.unitConfig.RequiresMountsFor = [
    config.services.navidrome.settings.MusicFolder
  ];

  networking.firewall.extraInputRules = ''
    iifname ${config.services.tailscale.interfaceName} tcp dport ${toString config.services.navidrome.settings.Port} accept
  '';
}
