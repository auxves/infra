{ ... }: {
  flake.modules.nixos.tide = { config, ... }:
    let
      cfg = config.apps.radicale;
    in
    {
      apps.radicale = {
        volumes = {
          radicale = { type = "zfs"; };
        };

        containers = {
          radicale = {
            image = "tomsquest/docker-radicale:3.9.3.1@sha256:8f25c3b88ec5993184590434d3c13f6c9f9717be96e386aa3b50b4feca8487d1";
            volumes = [
              "${cfg.volumes.radicale.path}:/data"
              "${./radicale.conf}:/config/config"
            ];
          };
        };

        ingresses = {
          app = {
            domain = "radicale.auxves.dev";
            container = "radicale";
            port = 5232;
          };
        };
      };

      monitoring.checks = [{
        name = "radicale";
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
