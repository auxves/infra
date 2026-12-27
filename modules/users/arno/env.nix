{ ... }: {
  flake.modules.homeManager.users-arno = args@{ pkgs, lib, config, ... }: {
    launchd.agents.gui-env =
      let
        osConfig = args.osConfig or null;
        hasOs = osConfig != null;

        names = lib.unique (
          [ "PATH" ]
          ++ lib.attrNames config.home.sessionVariables
          ++ lib.attrNames config.home.sessionSearchVariables
          ++ (if hasOs
          then lib.attrNames osConfig.environment.variables
          else [ "NIX_PROFILES" "NIX_SSL_CERT_FILE" "XDG_DATA_DIRS" ])
        );

        systemEnv =
          if hasOs then ''
            . ${osConfig.system.build.setEnvironment}
          '' else ''
            nixProfile=/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
            if [ -e "$nixProfile" ]; then . "$nixProfile"; fi
          '';

        setGuiEnv = pkgs.writeShellScript "set-gui-env" ''
          ${systemEnv}
          . ${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh

          for name in ${lib.escapeShellArgs names}; do
            if [ -n "''${!name+x}" ]; then
              /bin/launchctl setenv "$name" "''${!name}"
            fi
          done
        '';
      in
      lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        enable = true;
        config = {
          ProgramArguments = [
            "/usr/bin/env"
            "-i"
            "HOME=${config.home.homeDirectory}"
            "USER=${config.home.username}"
            "PATH=/usr/bin:/bin:/usr/sbin:/sbin"
            "${setGuiEnv}"
          ];
          RunAtLoad = true;
        };
      };
  };
}
