{
  flake.overlays.patches = final: prev: {
    yabai = prev.yabai.overrideAttrs (_old: {
      version = "v7.14.0";
      src = final.fetchFromGitHub {
        owner = "Christian-SC26";
        repo = "yabai";
        rev = "v7.14.0";
        hash = "sha256-H0gu99V+ofIXcNIKmmiMqI9eR1NO/NxgP7H1Q+MF4Zs=";
      };
      doInstallCheck = false;
    });
  };
}
