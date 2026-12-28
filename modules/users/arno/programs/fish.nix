{ ... }: {
  flake.modules.homeManager.fish = { pkgs, ... }: {
    programs.fish = {
      enable = true;

      interactiveShellInit = ''
        set fish_greeting
      '';

      plugins = [
        {
          name = "bass";
          src = pkgs.fishPlugins.bass.src;
        }
      ];
    };

    home.packages = with pkgs; [
      bat
      fd
      fzf
    ];
  };
}
