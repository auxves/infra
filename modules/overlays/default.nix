{ config, inputs, withSystem, ... }:
let
  overlays = config.flake.overlays;
in
{
  flake.overlays = {
    default = _final: prev:
      withSystem prev.stdenv.hostPlatform.system ({ config, ... }: config.legacyPackages);

    all = inputs.nixpkgs.lib.composeManyExtensions [
      overlays.default
      overlays.patches
      inputs.fenix.overlays.default
    ];

    unstable = final: _: {
      unstable = import inputs.unstable {
        inherit (final) config overlays;
        system = final.stdenv.hostPlatform.system;
      };
    };
  };
}
