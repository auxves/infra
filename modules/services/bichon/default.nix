{ ... }: {
  flake.modules.nixos.tide = { config, ... }:
    let
      cfg = config.apps.bichon;
    in
    {
      sops.secrets."bichon/env" = { };

      apps.bichon = { ... }: {
        volumes = {
          data = { type = "zfs"; };
        };

        containers = {
          bichon = {
            image = "docker.io/rustmailer/bichon:2.5.1@sha256:9e2f46ffbd693912398ff223195ad8139a8f61ba65b0d1396bedee0a115ab5e0";

            volumes = [
              "${cfg.volumes.data.path}:/data"
            ];

            environment = {
              BICHON_PUBLIC_URL = "https://${cfg.ingresses.app.domain}";
              BICHON_ROOT_DIR = "/data";
              BICHON_LOG_LEVEL = "info";
            };

            environmentFiles = [ config.sops.secrets."bichon/env".path ];
          };
        };

        ingresses = {
          app = {
            container = "bichon";
            port = 15630;
          };
        };
      };

      monitoring.checks = [{
        name = "bichon";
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
