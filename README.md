# platform-nix

Shared nixpkgs revision and Nix helpers for Kivra's repositories and CI runner images.

## One revision for the whole fleet

Repositories do not pin nixpkgs themselves. They take this flake as an input and point their own
`nixpkgs` at it, so a single tag here moves everyone together:

```nix
{
  inputs = {
    kivra-nix.url = "github:kivra/platform-nix/v2026.12.0";
    nixpkgs.follows = "kivra-nix/nixpkgs";
  };

  outputs =
    { kivra-nix, nixpkgs, ... }:
    kivra-nix.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs { inherit system; };
        packages = [ pkgs.jq ];
      in
      {
        formatter = kivra-nix.formatter.${system};
        devShells.default = pkgs.mkShell {
          buildInputs = packages;
          shellHook = kivra-nix.lib.printVersions packages;
        };
      }
    );
}
```

That buys more than tidiness:

- **Cold CI jobs get faster.** The runner images bake this exact revision into their Nix store. A
  repository whose lock matches resolves nixpkgs from there instead of downloading and unpacking
  the tarball, which takes several seconds.

## nixpkgs-unstable is the exception, not an alternative

Take packages from `nixpkgs`. Reach for `nixpkgs-unstable` only when stable cannot serve: a
security fix that has not reached the release branch, or a version a tool genuinely requires.

```nix
inputs.nixpkgs-unstable.follows = "kivra-nix/nixpkgs-unstable";
```

Pull the individual package from it, not the whole toolchain, and drop the follows again once
stable catches up.

## What it exposes

| Output | What it is |
| --- | --- |
| `lib.eachDefaultSystem` | Maps a function over the default systems |
| `lib.eachSystem` | The same, for an explicit system list |
| `lib.defaultSystems` | `x86_64-linux`, `aarch64-linux`, `aarch64-darwin` |
| `lib.printVersions` | Shell snippet listing a package list's versions, for a `shellHook` |
| `formatter.<system>` | `nixfmt`, so `nix fmt` works in consumers |

`nix flake show` prints `lib: unknown` — it only descends into outputs it knows, and most of `lib`
is functions. Use `nix eval .#lib --apply builtins.attrNames` to see it.

## Picking up nixpkgs patches

`flake.lock` freezes one revision of the channel, and nothing moves it on its own:

```bash
task update-flake
```

It branches off `main`, runs `nix flake update`, pushes, and opens a draft pull request. Merging
it tags a release, which sends the new revision to the fleet.

## Releasing

CI tags every merge to `main` that changes `flake.nix` or `flake.lock`, and only those: a tag that
consumers cannot distinguish from a real bump costs the whole fleet a round of Renovate pull
requests for nothing.

Tags are `v<YEAR>.<MONTH>.<N>`, with `N` counting bumps within the month. The month is deliberately
not zero-padded — `v2026.01.0` is invalid semver, and Renovate would stop ordering the versions.

## Working in this directory

```bash
direnv allow    # enable the flake's devShell
# or
nix develop

# Run CI locally
task ci
```
