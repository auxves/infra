{ inputs, config, lib, ... }: {
  flake.dns.records."*.dev.auxves.dev" =
    let addrs = config.flake.hosts.tide.cfg.meta.addresses.internal; in
    lib.optionals (addrs.v4 != null) [
      { type = "A"; value = addrs.v4; }
    ] ++ lib.optionals (addrs.v6 != null) [
      { type = "AAAA"; value = addrs.v6; }
    ];

  flake.modules.nixos.tide = { config, pkgs, ... }:
    let
      containerAddress = "10.100.0.2";
      hostAddress = "10.100.0.1";

      yaml = pkgs.formats.yaml { };

      devDynamicConfig = yaml.generate "dev.yaml" {
        http = {
          routers = {
            dev = {
              rule = "Host(`*.dev.auxves.dev`)";
              entryPoints = [ "internal" ];
              service = "dev";
              tls = {
                certResolver = "letsencrypt";
                domains = [
                  {
                    main = "*.dev.auxves.dev";
                    sans = [ "dev.auxves.dev" ];
                  }
                ];
              };
            };
          };

          services = {
            dev = {
              loadBalancer = {
                servers = [{ url = "http://${config.containers.dev-container.localAddress}:80"; }];
              };
            };
          };
        };
      };
    in
    {
      networking.nat = {
        enable = true;
        externalInterface = "lan";
        internalInterfaces = [ "ve-dev-contopz4" ];
      };

      containers.dev-container = {
        autoStart = true;
        restartIfChanged = false;
        privateNetwork = true;
        hostAddress = hostAddress;
        localAddress = containerAddress;

        privateUsers = "pick";

        forwardPorts = [
          { protocol = "tcp"; hostPort = 44622; containerPort = 22; }
        ];

        config = { lib, pkgs, ... }: {
          imports = with inputs.self.modules.nixos; [
            nix
          ];

          system.stateVersion = "26.05";

          nix.registry = lib.mkForce (lib.mapAttrs (_: value: { flake = value; }) inputs.self.inputs);

          networking.useDHCP = false;
          networking.defaultGateway = hostAddress;
          networking.nameservers = [ "1.1.1.1" "9.9.9.9" ];
          networking.useHostResolvConf = lib.mkForce false;
          networking.firewall.allowedTCPPorts = [ 22 80 ];

          networking.firewall.interfaces."podman+".allowedUDPPorts = [ 53 5353 ];

          virtualisation.podman = {
            enable = true;
            dockerCompat = true;
            dockerSocket.enable = true;

            autoPrune = {
              enable = true;
              dates = "daily";
              flags = [ "--all" ];
            };

            defaultNetwork.settings.dns_enabled = true;
          };

          virtualisation.oci-containers = {
            backend = "podman";
            containers.traefik = {
              image = "traefik:v3.8.2@sha256:72627d0bb6cf903d5bf83bc5c7ed623172b1d1abc3dd750cc00fb8f6890fe531";
              ports = [ "80:80/tcp" ];
              volumes = [ "/run/podman/podman.sock:/var/run/docker.sock:ro" ];
              cmd = [
                "--providers.docker=true"
                "--providers.docker.exposedByDefault=false"
                "--entryPoints.web.address=:80"
              ];
            };
          };

          services.openssh = {
            enable = true;
            settings.PermitRootLogin = "prohibit-password";
          };

          users.users.root.openssh.authorizedKeys.keys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINHiwuwSpFayBr5vka7mNjmFkPlKXK7bUkRYxJspY5WE auxves"
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBdVybiJ58SJHLY7wRVLwjAX675PBbRCzNjJ60ui5wFw auxves-agent"
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINdm2DDJXhxbA55IcEphEW+5RZfFSr5Rzq8aHOT321YP auxves-worker-bob"
          ];

          environment.systemPackages = with pkgs; [
            curl
            openssl
            iproute2
            neovim
            git
            jq
            python3
            bind
            ripgrep
            rsync
            htop

            docker-client
            podman-compose
          ];
        };
      };

      systemd.services."container@dev-container" = {
        reloadIfChanged = true;
        serviceConfig = {
          MemoryMax = "16G";
          CPUQuota = "200%";
        };
      };

      # Fix issue with networkd messing up host networking
      systemd.network.networks."20-container-ve-dev-contopz4" = {
        matchConfig.Name = "ve-dev-contopz4";
        linkConfig.Unmanaged = true;
      };

      traefik.dynamicConfigs = [ devDynamicConfig ];
    };

  perSystem = { pkgs, ... }: {
    checks.system-dev-container =
      let
        drv = inputs.self.hosts.tide.cfg.containers.dev-container.config.system.build.toplevel;
        drvPath = builtins.unsafeDiscardStringContext drv.drvPath;
      in
      pkgs.runCommand "system-dev-container-evaluates" { } ''
        echo ${drvPath} > $out
      '';
  };
}
