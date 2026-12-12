{ ... }: {
  flake.modules.nixos.tide = { config, ... }:
    let
      cfg = config.apps.pocket-id;
    in
    {
      sops.secrets."pocket-id/env" = { };

      apps.pocket-id = {
        volumes = {
          data = { type = "zfs"; };
        };

        containers = {
          pocket-id = {
            image = "ghcr.io/pocket-id/pocket-id:v3.0.0@sha256:1245337d448f53626d7dad60babd8971360ffc1feef7950a49664b6ba69d7002";

            volumes = [
              "${cfg.volumes.data.path}:/app/data"
            ];

            environment = {
              APP_URL = "https://${cfg.ingresses.app.domain}";
              TRUST_PROXY = "true";
              PUID = "0";
              PGID = "0";
            };

            environmentFiles = [ config.sops.secrets."pocket-id/env".path ];
          };
        };

        ingresses = {
          app = {
            type = "public";
            domain = "id.auxves.dev";
            container = "pocket-id";
            port = 1411;
          };
        };
      };

      monitoring.checks = [{
        name = "pocket-id";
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
