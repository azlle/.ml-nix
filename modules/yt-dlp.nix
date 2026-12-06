# modules/yt-dlp.nix
{ delib, ... }:
delib.module {
  name = "yt-dlp";

  home.always = {
    imports = [
      (
        { pkgs, wsl, ... }:
        let
          yt-dlp-ejs = pkgs.python3Packages.yt-dlp-ejs.overrideAttrs (
            finalAttrs: _: {
              version = "0.9.0";
              src = pkgs.fetchFromGitHub {
                owner = "yt-dlp";
                repo = "ejs";
                tag = finalAttrs.version;
                hash = "sha256-FcPmzfDM+mkxAxY4+MsMjgelQdb33z81351pNeBFKaM=";
              };
              pnpmDeps = pkgs.fetchPnpmDeps {
                inherit (finalAttrs) pname version src;
                pnpm = pkgs.pnpm_10;
                fetcherVersion = 3;
                hash = "sha256-95++ahL7kOLuD79jwYy4Qs7K2Ai8OCqib/0ZzN2c4+c=";
              };
            }
          );

          yt-dlp = pkgs.yt-dlp.overrideAttrs (
            finalAttrs: oldAttrs: {
              version = "2026.12.06";
              src = pkgs.fetchFromGitHub {
                owner = "yt-dlp";
                repo = "yt-dlp";
                rev = finalAttrs.version;
                hash = "sha256-JVbE0mhbrygY9w3sKAf7kUawz9flY4UXHF+W1WsZSRw=";
              };
              propagatedBuildInputs = map (
                dep: if dep.pname or "" == "yt-dlp-ejs" then yt-dlp-ejs else dep
              ) oldAttrs.propagatedBuildInputs;
            }
          );

          cookiesFromBrowser =
            if wsl then
              "firefox:/mnt/c/Users/Eeshta/AppData/Roaming/Mozilla/Firefox/Profiles/907uf8a4.default-nightly"
            else
              "firefox";
        in
        {
          programs.yt-dlp = {
            enable = true;
            package = yt-dlp;

            settings = {
              output = "$HOME/ydl_dest/%(extractor_key)s/%(uploader_id)s/%(timestamp>%Y-%m-%d_%H-%M)s_%(title)s_%(id)s.%(ext)s";
              cookies-from-browser = cookiesFromBrowser;
              embed-thumbnail = true;
              embed-metadata = true;
              sleep-requests = "5";
              sleep-interval = "5";
              max-sleep-interval = "10";
            };
          };
        }
      )
    ];
  };
}
