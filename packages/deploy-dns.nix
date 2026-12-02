{ ... }: {
  perSystem = { pkgs, ... }: {
    packages.deploy-dns = pkgs.callPackage ./_deploy-dns { };
  };
}
