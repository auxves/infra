{ lib, ... }: {
  perSystem = { config, pkgs, ... }: {
    checks = lib.filterAttrs
      (_: lib.meta.availableOn pkgs.stdenv.hostPlatform)
      config.packages;
  };
}
