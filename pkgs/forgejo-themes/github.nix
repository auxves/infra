{ fetchurl, runCommand }:
let
  themeBase = fetchurl {
    url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.8.0/theme-github-base.tar.gz";
    sha256 = "11882865ff67a1db48bd66316f13006690b59d945f31211e9265f1b9a48906ac";
  };

  themeAccessibility = fetchurl {
    url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.8.0/theme-github-accessibility.tar.gz";
    sha256 = "6db344fd24e6a2a02f2572b30c31874091aeaf3e1d9aef1b72f786faaaeca519";
  };

  themeTemplates = fetchurl {
    url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.8.0/theme-github-templates.tar.gz";
    sha256 = "a4f3f23688c5636c45188536b9f730e8e3d49cf96e779e19966757aa6a6c1b32";
  };

  themeWording = fetchurl {
    url = "https://github.com/whereareiam/forgejo-github-theme/releases/download/1.8.0/theme-github-wording.tar.gz";
    sha256 = "ed7eb0913a7909a42200e865fc0c66df22b096d7121a6086c190d9ab3636bf42";
  };
in
runCommand "forgejo-github-theme-1.8.0" { } ''
  mkdir -p $out
  tar -xzf ${themeTemplates} -C $out
  tar -xzf ${themeWording} -C $out
  tar -xzf ${themeBase} -C $out/public/assets/css
  tar -xzf ${themeAccessibility} -C $out/public/assets/css
''
