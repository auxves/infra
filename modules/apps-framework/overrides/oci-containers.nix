{ ... }: {
  flake.modules.nixos.oci-containers = { config, lib, ... }: {
    options.virtualisation.oci-containers.containers = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options.service = lib.mkOption {
          type = lib.types.attrs;
          default = { };
          description = ''
            Additional systemd service options for the container's unit.
          '';
        };
      });
    };

    config.systemd.services = lib.mapAttrs'
      (_name: container: lib.nameValuePair container.serviceName container.service)
      config.virtualisation.oci-containers.containers;
  };
}
