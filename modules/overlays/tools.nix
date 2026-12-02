{ ... }: {
  flake.overlays.tools = final: prev: {
    buildNuModule = final.callPackage ./_buildNuModule { };
    writeNushellApplication = final.callPackage ./_writeNushellApplication { };
  };
}
