{ inputs, ... }: {
  imports = [ inputs.treefmt-nix.flakeModule ];

  perSystem = { ... }: {
    treefmt = {
      programs.nixpkgs-fmt.enable = true;
      programs.deadnix.enable = true;

      programs.yamlfmt = {
        enable = true;
        settings.formatter.retain_line_breaks = true;
      };

      programs.prettier = {
        enable = true;
        includes = [ "*.json" ];
      };

      programs.shellcheck = {
        enable = true;
        severity = "warning";
        excludes = [ ".envrc" ];
      };

      programs.shfmt = {
        enable = true;
        simplify = true;
        indent_size = 2;
      };

      settings.excludes = [ "**/secrets.yaml" ];
    };
  };
}
