{ inputs, ... }: {
  flake.modules.nixos.tide = { config, pkgs, ... }:
    let
      cfg = config.apps.forgejo;
    in
    {
      imports = [ inputs.self.modules.nixos.forgejo-runner ];

      apps.forgejo = {
        settings.runner = {
          runner.capacity = 5;
          runner.fetch_interval = "10s";
        };

        volumes = {
          forgejo = { type = "zfs"; };
        };

        containers = {
          forgejo = {
            image = "codeberg.org/forgejo/forgejo:17.0.2@sha256:879f4f10a98e3e167b32cde5f7ae3af0163d50bfacf567559a27a0e95a95670c";

            environment = {
              FORGEJO__SERVER__DOMAIN = cfg.ingresses.app.domain;
              FORGEJO__SERVER__ROOT_URL = "https://${cfg.ingresses.app.domain}/";
              FORGEJO__UI__THEMES = "forgejo-auto,forgejo-light,forgejo-dark,gitea-auto,gitea-light,gitea-dark,github-auto,github-light,github-dark,github-soft-dark,github-colorblind-auto,github-colorblind-light,github-colorblind-dark";
              FORGEJO__UI__DEFAULT_THEME = "github-auto";
            };

            volumes = [
              "${cfg.volumes.forgejo.path}:/data"
              "${pkgs.forgejo-themes.github}/public:/data/gitea/public:ro"
              "${pkgs.forgejo-themes.github}/templates:/data/gitea/templates:ro"
            ];
          };
        };

        ingresses = {
          app = {
            type = "public";
            domain = "forge.auxves.dev";
            container = "forgejo";
            port = 3000;
          };
        };
      };

      monitoring.checks = [{
        name = "forgejo";
        group = "services";
        url = "https://${cfg.ingresses.app.domain}";
        interval = "1m";
        alerts = [{ type = "discord"; }];
        conditions = [
          "[STATUS] == 200"
        ];
      }];
    };

  flake.modules.nixos.harpy = {
    imports = [ inputs.self.modules.nixos.forgejo-runner ];

    apps.forgejo.settings.runner = {
      runner.capacity = 2;
    };
  };
}
