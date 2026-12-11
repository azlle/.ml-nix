# modules/ai-agents.nix
{ delib, ... }:
delib.module {
  name = "ai-agents";

  home.always = {
    programs = {
      antigravity-cli = {
        enable = true;
        mutableSettings = true;
        settings = {
          agentMode = "auto";
        };
      };

      claude-code = {
        enable = true;
        mutableSettings = true;
        settings = {
          permissions = {
            defaultMode = "auto";
          };
        };
      };
    };
  };
}
