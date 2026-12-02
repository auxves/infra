{ inputs, lib, ... }: {
  flake.lib =
    let
      hostList = builtins.attrValues inputs.self.hosts;

      pullableContainer = container:
        container.imageFile == null && container.imageStream == null;

      collectContainerImages = apps: include:
        lib.sort builtins.lessThan (lib.unique (lib.concatMap
          (app: lib.mapAttrsToList
            (_: container: container.image)
            (lib.filterAttrs
              (_: container: pullableContainer container && include container)
              app.containers))
          (builtins.attrValues apps)));
    in
    {
      mkNixos = system: name: {
        ${name} = inputs.nixpkgs.lib.nixosSystem {
          modules = [
            inputs.self.modules.nixos.${name}
            { nixpkgs.hostPlatform = lib.mkDefault system; }
            { nixpkgs.overlays = with inputs.self.overlays; [ all unstable ]; }
            { networking.hostName = name; }
          ];
        };
      };

      mkDarwin = system: name: {
        ${name} = inputs.darwin.lib.darwinSystem {
          modules = [
            inputs.self.modules.darwin.${name}
            { nixpkgs.hostPlatform = lib.mkDefault system; }
            { nixpkgs.overlays = with inputs.self.overlays; [ all unstable ]; }
            { networking.hostName = name; }
          ];
        };
      };

      filterHosts = predicate: builtins.filter predicate hostList;

      inherit collectContainerImages;

      containerImagesForHost = host: collectContainerImages host.cfg.apps (_: true);

      replaceAll = attrs: builtins.replaceStrings
        (builtins.attrNames attrs)
        (builtins.attrValues attrs);
    };
}
