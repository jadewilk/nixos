{
  ...
}:
{
  nixpkgs.overlays = [
    (import ./marvisclient-linux)

    # until https://github.com/NixOS/nixpkgs/pull/607248 hits unstable
    (final: prev: {
      npm-lockfile-fix = prev.callPackage ./npm-lockfile-fix/package.nix { };
    })

    # until https://github.com/NixOS/nixpkgs/pull/607236 hits unstable
    (final: prev: {
      gnustep-base = prev.callPackage ./gnustep-base/package.nix { };
    })

    # until https://github.com/NixOS/nixpkgs/pull/553443 hits unstable
    (final: prev: {
      redisinsight = prev.callPackage ./redisinsight/package.nix { };
    })

    # until https://github.com/NixOS/nixpkgs/pull/606647 hits unstable
    (final: prev: {
      intellij-idea = prev.callPackage ./intellij-idea/package.nix { };
    })
  ];
}
