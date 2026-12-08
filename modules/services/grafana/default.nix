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
            image = "grafana/grafana:13.4.0@sha256:0dcf4655bb133fe9f477dadc16c89b28d3da234b4598221ea693c391ac0d68b2";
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
