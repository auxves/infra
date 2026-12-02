{ ... }: {
  flake.overlays.pythonPackages = final: prev: {
    pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
      (python-final: python-prev: { })
    ];
  };
}
