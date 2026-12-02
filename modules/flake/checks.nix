{ lib, ... }: {
  perSystem = { config, pkgs, ... }: {
    # docker-images-check runs in CI via `nix run`; building it as a check would pass without validating images.
    checks = lib.filterAttrs
      (name: pkg: name != "docker-images-check" && lib.meta.availableOn pkgs.stdenv.hostPlatform pkg)
      config.packages;
  };
}
