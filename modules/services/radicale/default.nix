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
            image = "tomsquest/docker-radicale:3.9.4.0@sha256:561e42aa1fd9b5c1b96f8f8066aacb717a24ae4743142e5d24627f2506d8c5c5";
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
