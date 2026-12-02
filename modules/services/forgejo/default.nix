{ inputs, ... }: {
  flake.modules.nixos.tide = { config, pkgs, ... }:
    let
      cfg = config.apps.forgejo;

      themeBase = pkgs.fetchurl {
        url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.7.0/theme-github-base.tar.gz";
        sha256 = "242edaae409735509fc362e6676d4332099bb3eedf22a2f37a64d2358d655aa8";
      };

      themeTemplates = pkgs.fetchurl {
        url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.7.0/theme-github-templates.tar.gz";
        sha256 = "6c513320584fc3d77b11c59e4dfb97b14279a4e09154c44768772a1d9e0cc2c3";
      };

      themeWording = pkgs.fetchurl {
        url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.7.0/theme-github-wording.tar.gz";
        sha256 = "19b2eda2edf2733e30823784b398957393c9d3c0add77e040d496567e06ede6d";
      };

      githubTheme = pkgs.runCommand "forgejo-github-theme-1.7.0" { } ''
        mkdir -p $out
        tar -xzf ${themeTemplates} -C $out
        tar -xzf ${themeWording} -C $out
        tar -xzf ${themeBase} -C $out/public/assets/css
      '';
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
              FORGEJO__UI__THEMES = "forgejo-auto,forgejo-light,forgejo-dark,gitea-auto,gitea-light,gitea-dark,github-auto,github-light,github-dark,github-soft-dark";
              FORGEJO__UI__DEFAULT_THEME = "github-auto";
            };

            volumes = [
              "${cfg.volumes.forgejo.path}:/data"
              "${githubTheme}/public:/data/gitea/public:ro"
              "${githubTheme}/templates:/data/gitea/templates:ro"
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
