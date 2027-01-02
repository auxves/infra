{ inputs, ... }: {
  flake.modules.nixos.tide = { config, pkgs, ... }:
    let
      cfg = config.apps.forgejo;
    in
    {
      imports = [ inputs.self.modules.nixos.forgejo-runner ];

      apps.forgejo = {
        settings.runner = {
          runner.capacity = 3;
        };

        volumes = {
          forgejo = { type = "zfs"; };
        };

        containers = {
          forgejo = {
            image = "codeberg.org/forgejo/forgejo:17.0.5@sha256:cc87192575a363d76959d00d45a59d6412e965b48f06d43dca326fbbfaa0a8c5";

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

  # Email records
  flake.dns.records = {
    "forge.auxves.dev" = [
      {
        type = "TXT";
        values = [
          "purelymail_ownership_proof=ef9aed4ebcafe015df8d7d38415760ea03defebfa73d3ffc742e844dbb057e19de99007f4563392445c9816635b3518b7a3874636968119663d4c8700bdde5d9"
          "v=spf1 include:_spf.purelymail.com -all"
        ];
      }
      {
        type = "MX";
        value = {
          exchange = "mailserver.purelymail.com.";
          preference = 50;
        };
      }
    ];

    "purelymail1._domainkey.forge.auxves.dev" = [{
      type = "CNAME";
      value = "key1.dkimroot.purelymail.com.";
    }];

    "purelymail2._domainkey.forge.auxves.dev" = [{
      type = "CNAME";
      value = "key2.dkimroot.purelymail.com.";
    }];

    "purelymail3._domainkey.forge.auxves.dev" = [{
      type = "CNAME";
      value = "key3.dkimroot.purelymail.com.";
    }];

    "_dmarc.forge.auxves.dev" = [{
      type = "CNAME";
      value = "dmarcroot.purelymail.com.";
    }];
  };
}
