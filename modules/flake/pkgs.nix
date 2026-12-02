{ inputs, ... }: {
  imports = [ inputs.pkgs-by-name.flakeModule ];

  perSystem = { config, ... }: {
    pkgsDirectory = "${inputs.self}/pkgs";
    pkgsFilterByPlatforms = true;

    checks = config.packages;
  };
}
