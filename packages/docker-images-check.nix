{ self, lib, ... }: {
  perSystem = { pkgs, ... }:
    let
      internal = self.lib.internal;

      hosts = internal.filterHosts (host: host.variant == "nixos");

      ociPlatforms = {
        "x86_64-linux" = "linux/amd64";
        "aarch64-linux" = "linux/arm64";
      };

      platformForHost = host:
        let
          system = host.cfg.nixpkgs.hostPlatform.system;
        in
          ociPlatforms.${system}
            or (throw "docker-images-check: no OCI platform mapping for system ${system}");

      pairsForHost = host:
        map
          (image: { inherit image; platform = platformForHost host; })
          (internal.containerImagesForHost host);

      grouped = lib.groupBy (pair: pair.image)
        (lib.concatMap pairsForHost hosts);

      entries = lib.sort (a: b: a.image < b.image)
        (lib.mapAttrsToList
          (image: pairs: {
            inherit image;
            platforms = lib.sort builtins.lessThan
              (lib.unique (map (pair: pair.platform) pairs));
          })
          grouped);

      lines = lib.concatMap
        (entry: map (platform: "${entry.image} ${platform}") entry.platforms)
        entries;

      imageList = pkgs.writeText "docker-images.txt" (lib.concatStringsSep "\n" lines);
    in
    {
      packages.docker-images-check = pkgs.writeShellApplication {
        name = "docker-images-check";

        runtimeInputs = with pkgs; [
          bash
          coreutils
          findutils
          gnugrep
          jq
          skopeo
        ];

        text = ''
          export SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
          bash ${./docker-images-check/check.sh} ${imageList}
        '';

        meta.platforms = lib.platforms.linux;
      };
    };
}
