{ inputs, ... }: {
  flake.overlays.patches = final: prev:
    inputs.nixpkgs.lib.composeManyExtensions [
    ]
      final
      prev;
}
