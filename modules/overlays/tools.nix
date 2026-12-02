{ ... }: {
  flake.overlays.tools = final: prev: {
    buildNuModule = final.callPackage ../../tools/buildNuModule { };
    writeNushellApplication = final.callPackage ../../tools/writeNushellApplication { };
  };
}
