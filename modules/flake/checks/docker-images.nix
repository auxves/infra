{ lib, ... }: {
  perSystem = { pkgs, ... }: {
    checks = lib.optionalAttrs pkgs.stdenv.isLinux {
      docker-images = pkgs.callPackage ./_docker-images { };
    };
  };
}
