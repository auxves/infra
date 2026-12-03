{ fetchurl, runCommand }:
let
  themeBase = fetchurl {
    url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.7.0/theme-github-base.tar.gz";
    sha256 = "242edaae409735509fc362e6676d4332099bb3eedf22a2f37a64d2358d655aa8";
  };

  themeAccessibility = fetchurl {
    url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.7.0/theme-github-accessibility.tar.gz";
    sha256 = "baeaf759895bc9174b67a741a144c65c44a8d63f82ac1141de693d76671ff14c";
  };

  themeTemplates = fetchurl {
    url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.7.0/theme-github-templates.tar.gz";
    sha256 = "6c513320584fc3d77b11c59e4dfb97b14279a4e09154c44768772a1d9e0cc2c3";
  };

  themeWording = fetchurl {
    url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.7.0/theme-github-wording.tar.gz";
    sha256 = "19b2eda2edf2733e30823784b398957393c9d3c0add77e040d496567e06ede6d";
  };
in
runCommand "forgejo-github-theme-1.7.0" { } ''
  mkdir -p $out
  tar -xzf ${themeTemplates} -C $out
  tar -xzf ${themeWording} -C $out
  tar -xzf ${themeBase} -C $out/public/assets/css
  tar -xzf ${themeAccessibility} -C $out/public/assets/css
''
