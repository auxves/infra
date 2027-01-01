{ ... }: {
  flake.modules.nixos.tide = { config, ... }:
    let
      cfg = config.apps.pocket-id;
    in
    {
      sops.secrets."pocket-id/env" = { };

      apps.pocket-id = {
        volumes = {
          data = { type = "zfs"; acls = [ "u:65532:rwx" ]; };
        };

        containers = {
          pocket-id = {
            image = "ghcr.io/pocket-id/pocket-id:v3.6.0@sha256:ac9641f9d6edf9f98f02aa946706206fea63ffe18e8d7c05fe142c8f03b9de21";

            volumes = [
              "${cfg.volumes.data.path}:/app/data"
            ];

            environment = {
              APP_URL = "https://${cfg.ingresses.app.domain}";
              TRUST_PROXY = "true";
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
