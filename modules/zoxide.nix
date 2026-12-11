# modules/zoxide.nix
{ delib, ... }:
delib.module {
  name = "zoxide";

  home.always = {
    imports = [
      (
        {
          pkgs,
          config,
          lib,
          ...
        }:
        let
          cfg = config.programs.zoxide;
          zoxideZshInit = pkgs.runCommand "zoxide-zsh-init" { } ''
            mkdir -p "$out"
            ${lib.getExe cfg.package} init zsh ${lib.concatStringsSep " " cfg.options} > "$out/init.zsh"
            ${lib.getExe config.programs.zsh.package} -c 'zcompile "$1"' _ "$out/init.zsh"
          '';
        in
        {
          programs.zoxide = {
            enable = true;

            options = [
              "--cmd cd"
              "--hook prompt"
            ];
          };

          # home.shell.enableShellIntegration = false によりデフォルトの毎回 fork+eval を無効化し、
          # ビルド時に静的生成 + zcompile した初期化ファイルを同期読み込みする (0.03ms)。
          # compinit は sheldon + zsh-defer 経由で遅延実行されるため、補完登録も defer で行う。
          programs.zsh.initContent = lib.mkIf (cfg.enable && config.programs.zsh.enable) (
            lib.mkMerge [
              (lib.mkOrder 1100 ''
                source "${zoxideZshInit}/init.zsh"
              '')
              (lib.mkOrder 1550 ''
                zsh-defer -c '(( $+functions[compdef] )) && compdef __zoxide_z_complete cd'
              '')
            ]
          );
        }
      )
    ];
  };
}
