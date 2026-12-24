{ ... }: {
  flake.modules.nixos.tide = { config, ... }:
    let
      cfg = config.apps.grafana;
    in
    {
      apps.grafana = {
        volumes = {
          grafana = { type = "zfs"; };
        };

        containers = {
          grafana = {
            image = "grafana/grafana:13.4.1@sha256:5733544633c2af3000acf7cb689848aaa9a87f8562d15e3f27b3f0f1341263a7";
            user = "root:root";

            volumes = [
              "${cfg.volumes.grafana.path}:/var/lib/grafana"
            ];

            environment = {
              HOSTNAME = cfg.ingresses.app.domain;
              GF_SERVER_ROOT_URL = "https://${cfg.ingresses.app.domain}";
              GF_ANALYTICS_REPORTING_ENABLED = "false";
            };
          };
        };

        ingresses = {
          app = {
            domain = "grafana.auxves.dev";
            container = "grafana";
            port = 3000;
          };
        };
      };

      monitoring.checks = [{
        name = "grafana";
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
