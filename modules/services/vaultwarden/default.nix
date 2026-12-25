{ ... }: {
  flake.modules.nixos.tide = { config, ... }:
    let
      cfg = config.apps.vaultwarden;
    in
    {
      sops.secrets."vaultwarden/env" = { };

      apps.vaultwarden = {
        volumes = {
          data = { type = "zfs"; };
        };

        containers = {
          vaultwarden = {
            image = "ghcr.io/dani-garcia/vaultwarden:1.38.0@sha256:56a42f2a8c00a9cdc4ba9e4bcbbe752799d2fa602544b380aa487ca1013ff950";

            volumes = [
              "${cfg.volumes.data.path}:/data"
            ];

            environment = {
              DOMAIN = "https://${cfg.ingresses.app.domain}";

              SIGNUPS_ALLOWED = "false";

              SSO_ENABLED = "true";
              SSO_ONLY = "true";
              SSO_AUTHORITY = "https://${config.apps.pocket-id.ingresses.app.domain}";
              SSO_SCOPES = "email profile groups offline_access";
            };

            environmentFiles = [ config.sops.secrets."vaultwarden/env".path ];
          };
        };

        ingresses = {
          app = {
            domain = "bitwarden.auxves.dev";
            container = "vaultwarden";
            port = 80;
          };
        };
      };

      monitoring.checks = [{
        name = "vaultwarden";
        group = "services";
        url = "https://${cfg.ingresses.app.domain}";
        interval = "1m";
        alerts = [{ type = "discord"; }];
        conditions = [
          "[STATUS] == 200"
        ];
      }];
    };
}
