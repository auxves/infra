{ inputs, ... }: {
  imports = [ inputs.pkgs-by-name.flakeModule ];

  perSystem = { config, system, ... }: {
    _module.args.pkgs = import inputs.nixpkgs {
      inherit system;
      overlays = with inputs.self.overlays; [ all unstable ];
      config.allowUnfree = true;
    };

    pkgsDirectory = "${inputs.self}/pkgs";
    pkgsFilterByPlatforms = true;

    checks = config.packages;
  };
}
