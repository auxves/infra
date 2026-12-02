{ config, inputs, self, withSystem, ... }:
let
  overlays = config.flake.overlays;
in
{
  flake.overlays = {
    default = final: prev:
      withSystem prev.stdenv.hostPlatform.system ({ config, ... }: config.packages);

    all = inputs.nixpkgs.lib.composeManyExtensions [
      overlays.overlayTools
      overlays.pythonPackages
      overlays.patches
      overlays.tools
      overlays.default
      inputs.fenix.overlays.default
    ];

    overlayTools = final: prev: {
      inherit self;
      lib = prev.lib.extend overlays.lib;
    };

    unstable = final: _: {
      unstable = import inputs.unstable {
        inherit (final) config overlays;
        system = final.stdenv.hostPlatform.system;
      };
    };
  };
}
