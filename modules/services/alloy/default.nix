{ inputs, ... }: {
  flake.modules.nixos.alloy = { config, lib, ... }:
    let
      cfg = config.apps.alloy;
    in
    {
      options.alloy.scrapes = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          options = {
            targets = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              description = "Addresses to scrape, as host:port";
            };

            labels = lib.mkOption {
              type = lib.types.attrsOf lib.types.str;
              default = { };
              description = "Extra labels to attach to the targets";
            };
          };
        });
        default = { };
        description = "Host-service scrape jobs, rendered as JSON target files for Alloy file discovery";
      };

      config = {
        sops.secrets."alloy/env" = {
          sopsFile = "${inputs.self}/modules/hosts/secrets.yaml";
        };

        environment.etc = lib.mapAttrs'
          (name: scrape: {
            name = "alloy/targets/${name}.json";
            value = {
              text = builtins.toJSON [{
                targets = scrape.targets;
                labels = scrape.labels // {
                  job = name;
                  node = config.networking.hostName;
                };
              }];
              mode = "0644";
            };
          })
          config.alloy.scrapes;

        systemd.tmpfiles.rules = [
          "d /etc/alloy/targets 0755 root root -"
        ];

        apps.alloy = {
          volumes = {
            alloy = { type = "ephemeral"; };
          };

          containers = {
            alloy = {
              image = "grafana/alloy:v1.22.0@sha256:9acc2529bc1edb7f5b2bd801dd8334ebc80c158e3a9e5526ecd7c9a273d43189";
              user = "root:root";

              environment = {
                PROMETHEUS_DOMAIN = inputs.self.hosts.tide.cfg.apps.prometheus.ingresses.app.domain;
                LOKI_DOMAIN = inputs.self.hosts.tide.cfg.apps.loki.ingresses.app.domain;
              };

              environmentFiles = [ config.sops.secrets."alloy/env".path ];

              volumes = [
                "/run/podman/podman.sock:/var/run/docker.sock"
                "/var/log/journal:/var/log/journal:ro"
                "${cfg.volumes.alloy.path}:/data"
                "${./config}:/etc/alloy"
                "/etc/alloy/targets:/var/lib/alloy/targets"
              ];

              cmd = [
                "run"
                "--storage.path=/data"
                "--server.http.listen-addr=0.0.0.0:12345"
                "--disable-reporting"
                "/etc/alloy"
              ];
            };
          };

          ingresses = {
            app = {
              container = "alloy";
              port = 12345;
            };
          };
        };
      };
    };

  flake.modules.nixos.tide = {
    imports = [ inputs.self.modules.nixos.alloy ];
  };

  flake.modules.nixos.harpy = {
    imports = [ inputs.self.modules.nixos.alloy ];
  };

  perSystem = { pkgs, ... }: {
    checks.alloy-config = pkgs.runCommand "alloy-config"
      {
        nativeBuildInputs = [ pkgs.unstable.grafana-alloy ];
      }
      ''
        alloy validate ${inputs.self}/modules/services/alloy/config
        touch $out
      '';
  };
}
