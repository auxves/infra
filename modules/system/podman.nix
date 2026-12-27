{ ... }: {
  flake.modules.nixos.podman = { ... }: {
    networking.firewall.interfaces."podman+".allowedUDPPorts = [ 53 5353 ];

    virtualisation.podman = {
      enable = true;
      dockerCompat = true;

      autoPrune = {
        enable = true;
        dates = "weekly";
        flags = [ "--all" ];
      };

      defaultNetwork.settings = {
        dns_enabled = true;
        ipv6_enabled = true;

        subnets = [
          { gateway = "10.88.0.1"; subnet = "10.88.0.0/16"; }
          { gateway = "fd80::1"; subnet = "fd80::/64"; }
        ];
      };
    };

    environment.etc."containers/registries.conf".text = ''
      unqualified-search-registries = ["docker.io"]
    '';

    virtualisation.oci-containers.backend = "podman";
  };
}
