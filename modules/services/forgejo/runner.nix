{ inputs, ... }: {
  flake.modules.nixos.forgejo-runner = { config, lib, pkgs, ... }:
    let
      cfg = config.apps.forgejo;
    in
    {
      imports = [ inputs.forgejo-microvm-runner.nixosModules.default ];

      config = {
        sops.secrets."forgejo/runner/uuid" = { };
        sops.secrets."forgejo/runner/token" = { };

        sops.templates."forgejo/runner-config.yaml" = {
          content = builtins.toJSON (cfg.settings.runner // {
            server.connections.forgejo = {
              url = "https://${inputs.self.hosts.tide.cfg.apps.forgejo.ingresses.app.domain}";
              uuid = config.sops.placeholder."forgejo/runner/uuid";
              token = config.sops.placeholder."forgejo/runner/token";
            };
          });
          uid = 1000;
          restartUnits = [ "${cfg.containers.runner.serviceName}.service" ];
        };

        apps.forgejo = {
          options.settings = {
            runner = lib.mkOption {
              type = lib.types.attrsOf lib.types.anything;
              default = { };
              description = "Forgejo runner settings";
            };
          };

          config = {
            settings.runner = {
              runner = {
                capacity = lib.mkDefault 3;

                labels = [
                  "ubuntu-latest:microvm://standard"
                  "standard:microvm://standard"
                  "standard-kvm:microvm://standard-kvm"
                  "large:microvm://large"
                  "large-kvm:microvm://large-kvm"
                  "xlarge:microvm://xlarge"
                  "xlarge-kvm:microvm://xlarge-kvm"
                  "fjm-env-kvm:microvm://xlarge-kvm"
                ];
              };

              plugins.microvm.address = "unix:///run/forgejo-plugins/microvm.sock";

              cache = {
                enabled = true;
                dir = "/data/cache";
                proxy_port = 4000;
                actions_cache_url_override = "http://172.30.250.2:4000";
              };
            };

            volumes = {
              runner = { type = "ephemeral"; acls = [ "u:1000:rwx" ]; };
            };

            containers = {
              runner = {
                image = "data.forgejo.org/forgejo/runner:13.3.0@sha256:99467ac759767c1e47088d766dc452d70a64cd737b077e9a374cf97927c2f015";

                networks = [ "fjm-services:ip=172.30.250.2" ];

                volumes = [
                  "${cfg.volumes.runner.path}:/data"
                  "${config.sops.templates."forgejo/runner-config.yaml".path}:/data/config.yml"
                  "/run/forgejo-plugins:/run/forgejo-plugins"
                ];

                cmd = [ "forgejo-runner" "daemon" "--config=config.yml" ];

                extraOptions = [
                  "--group-add=${toString config.users.groups.forgejo-microvm.gid}"
                ];

                service.after = [ "forgejo-microvm-runner.service" ];
              };
            };
          };
        };

        users.groups.forgejo-microvm.gid = 987;

        services.forgejo-microvm-runner = {
          enable = true;
          maxConcurrentVMs = cfg.settings.runner.runner.capacity;
          serviceUid = 991;

          networkAllowlist = [ "172.30.250.0/24" ];

          images = {
            ci = { };
          };

          flavors = rec {
            standard = {
              image = "ci";
              vcpu = 2;
              memMib = 4 * 1024;
              scratchGib = 50;
            };

            large = {
              image = "ci";
              vcpu = 4;
              memMib = 8 * 1024;
              scratchGib = 70;
            };

            xlarge = {
              image = "ci";
              vcpu = 4;
              memMib = 16 * 1024;
              scratchGib = 100;
            };

            standard-kvm = standard // { nestedKvm = true; };
            large-kvm = large // { nestedKvm = true; };
            xlarge-kvm = xlarge // { nestedKvm = true; };
          };

          metrics = {
            enable = true;
            listen = "10.88.0.1:9036";
          };
        };

        # Metrics
        alloy.scrapes.forgejo-microvm = { targets = [ "host.containers.internal:9036" ]; };
        networking.firewall.interfaces.podman0.allowedTCPPorts = [ 9036 ];

        systemd.services.forgejo-microvm-runner.serviceConfig.LogExtraFields = [ "ALLOY_ENABLE=true" ];

        nix.settings = {
          extra-substituters = [ "https://forgejo-microvm-runner.cachix.org" ];
          extra-trusted-public-keys = [ "forgejo-microvm-runner.cachix.org-1:YHtzbftOj5uGapmkwaccL21nnkvkCsnmMZA4lGJHCVc=" ];
        };

        systemd.services.podman-network-fjm-services = {
          wantedBy = [ "multi-user.target" ];
          after = [ "podman.service" ];
          path = [ pkgs.podman ];

          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };

          script = ''
            podman network exists fjm-services || podman network create \
              --driver bridge \
              --subnet 172.30.250.0/24 \
              --gateway 172.30.250.1 \
              fjm-services
          '';
        };
      };
    };
}
