{ inputs
, lib
, writeText
, writeShellApplication
, bash
, coreutils
, findutils
, gnugrep
, jq
, skopeo
, cacert
}:
let
  hosts = inputs.self.lib.filterHosts (host: host.variant == "nixos");

  ociPlatforms = {
    "x86_64-linux" = "linux/amd64";
    "aarch64-linux" = "linux/arm64";
  };

  platformForHost = host:
    let
      system = host.cfg.nixpkgs.hostPlatform.system;
    in
      ociPlatforms.${system}
        or (throw "check-docker-images: no OCI platform mapping for system ${system}");

  pairsForHost = host:
    map
      (image: { inherit image; platform = platformForHost host; })
      (inputs.self.lib.containerImagesForHost host);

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

  imageList = writeText "docker-images.txt" (lib.concatStringsSep "\n" lines);
in
writeShellApplication {
  name = "check-docker-images";

  runtimeInputs = [
    bash
    coreutils
    findutils
    gnugrep
    jq
    skopeo
  ];

  text = ''
    export SSL_CERT_FILE=${cacert}/etc/ssl/certs/ca-bundle.crt
    bash ${./check.sh} ${imageList}
  '';
}
