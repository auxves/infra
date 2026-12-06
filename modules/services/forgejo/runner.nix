{ inputs, ... }: {
  flake.modules.nixos.forgejo-runner = { config, lib, pkgs, ... }:
    let
      cfg = config.apps.forgejo;

      yaml = pkgs.formats.yaml { };
      json = pkgs.formats.json { };

      initScript = pkgs.writeScript "init-runner.sh" ''
        #!/usr/bin/env sh

        export LABELS_FILE=".labels"
        export LABELS_CURRENT="$(cat $LABELS_FILE 2>/dev/null || echo 0)"

        if [ ! -e ".runner" ] || [ "$LABELS" != "$LABELS_CURRENT" ]; then
            # remove existing registration file, so that changing the labels forces a re-registration
            rm -f ".runner"

            # perform the registration
            forgejo-runner register --no-interactive \
                --instance "$INSTANCE" \
                --token "$TOKEN" \
                --name "$NAME" \
                --labels "$LABELS" \
                --config /data/config.yml

            # and write back the configured labels
            echo "$LABELS" > "$LABELS_FILE"
        fi

        sleep 2

        exec forgejo-runner -c /data/config.yml daemon
      '';

      configFile = yaml.generate "runner-config.yml" cfg.settings.runner;

      zotConfig = json.generate "zot-config.json" {
        distSpecVersion = "1.1.0";

        storage = {
          rootDirectory = "/var/lib/zot";
          gc = true;
          dedupe = true;
        };

        http = {
          address = "0.0.0.0";
          port = "5000";
          compat = [ "docker2s2" ];
        };

        log.level = "info";

        extensions.sync = {
          enable = true;

          registries = map
            (url: {
              urls = [ url ];
              onDemand = true;
              tlsVerify = true;
              preserveDigest = true;
              content = [{ prefix = "**"; }];
            }) [ "https://index.docker.io" "https://ghcr.io" "https://quay.io" ];
        };
      };

      labels = [
        "ubuntu-latest:microvm://standard"
        "standard:microvm://standard"
        "standard-kvm:microvm://standard-kvm"
        "large:microvm://large"
        "large-kvm:microvm://large-kvm"
        "xlarge:microvm://xlarge"
        "xlarge-kvm:microvm://xlarge-kvm"
      ];
    in
    {
      imports = [ inputs.forgejo-microvm-runner.nixosModules.default ];

      config = {
        sops.secrets."forgejo/runner-env" = { };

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
              runner = { type = "ephemeral"; };
              runner-cache = { type = "ephemeral"; };
              zot = { type = "ephemeral"; };
            };

            containers = {
              runner = {
                user = "root:root";
                image = "data.forgejo.org/forgejo/runner:13.3.0@sha256:99467ac759767c1e47088d766dc452d70a64cd737b077e9a374cf97927c2f015";

                networks = [ "fjm-services:ip=172.30.250.2" ];

                environment = {
                  NAME = config.networking.hostName;
                  INSTANCE = "https://${inputs.self.hosts.tide.cfg.apps.forgejo.ingresses.app.domain}";

                  LABELS = builtins.concatStringsSep "," labels;
                };

                environmentFiles = [ config.sops.secrets."forgejo/runner-env".path ];

                volumes = [
                  "${cfg.volumes.runner.path}:/data"
                  "${cfg.volumes.runner-cache.path}:/data/cache"
                  "${initScript}:/init-runner.sh"
                  "${configFile}:/data/config.yml"
                  "/run/forgejo-plugins:/run/forgejo-plugins"
                ];

                cmd = [ "/init-runner.sh" ];

                service.after = [ "forgejo-microvm-runner.service" ];
              };

              zot = {
                user = "root:root";
                image = "ghcr.io/project-zot/zot:v2.1.24@sha256:d8e106547699efc16c0267d7ff29efd7b17d93ecfc8c3b4d76437c2a690d9030";

                networks = [ "fjm-services:ip=172.30.250.3" ];

                volumes = [
                  "${zotConfig}:/etc/zot/config.json"
                  "${cfg.volumes.zot.path}:/var/lib/zot"
                ];

                service.after = [ "podman-network-fjm-services.service" ];
              };

            };
          };
        };

        services.forgejo-microvm-runner = {
          enable = true;
          maxConcurrentVMs = cfg.settings.runner.runner.capacity;

          networkAllowlist = [ "172.30.250.0/24" ];
          registryMirror = "http://172.30.250.3:5000";

          images = {
            ci = { };
          };

          flavors = rec {
            standard = {
              image = "ci";
              vcpu = 2;
              memMib = 8 * 1024;
              scratchGib = 40;
            };

            large = {
              image = "ci";
              vcpu = 4;
              memMib = 16 * 1024;
              scratchGib = 60;
            };

            xlarge = {
              image = "ci";
              vcpu = 6;
              memMib = 24 * 1024;
              scratchGib = 80;
            };

            standard-kvm = standard // { nestedKvm = true; };
            large-kvm = large // { nestedKvm = true; };
            xlarge-kvm = xlarge // { nestedKvm = true; };
          };
        };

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
