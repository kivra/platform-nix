{
  description = "Kivra's shared nixpkgs revision and Nix utility functions";

  # One nixpkgs revision for the whole fleet: repositories follow this flake
  # instead of pinning nixpkgs themselves, and the CI runner images bake the
  # same revision so a matching lock skips the nixpkgs fetch entirely.
  #
  # nixpkgs-unstable is the exception, not an alternative. Take packages from
  # `nixpkgs`; reach for unstable only when stable cannot serve, pull the single
  # package rather than the toolchain, and drop it again once stable catches up.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { nixpkgs, ... }:
    let
      defaultSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      # Transposes `system -> { attr = value; }` into `{ attr.<system> = value; }`.
      #
      # This is numtide/flake-utils' v1.0.0 eachSystem, inlined.
      eachSystem =
        systems: f:
        builtins.foldl' (
          attrs: system:
          let
            ret = f system;
          in
          builtins.foldl' (
            acc: key:
            acc
            // {
              ${key} = (acc.${key} or { }) // {
                ${system} = ret.${key};
              };
            }
          ) attrs (builtins.attrNames ret)
        ) { } systems;

      eachDefaultSystem = f: eachSystem defaultSystems f;

      # Given a list of packages, print their versions
      printVersions = buildInputs: ''
        echo -e "\e[38;2;255;200;150mPackages' info:\e[0m"
        for pkg in ${builtins.toString buildInputs}; do
          echo -e "\e[38;2;128;128;128m  - $(cut -d'-' -f2- <<<$pkg)\e[0m"
        done
      '';

      systemOutputs =
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          devPackages = [
            pkgs.gh
            pkgs.gitMinimal
            pkgs.go-task
            pkgs.jq
            pkgs.markdownlint-cli2
            pkgs.nixfmt
            pkgs.yamlfmt
            pkgs.yamllint
          ];
        in
        {
          formatter = pkgs.nixfmt;

          devShells.default = pkgs.mkShell {
            buildInputs = devPackages;
            shellHook = printVersions devPackages;
          };

        };
    in
    (eachSystem defaultSystems systemOutputs)
    // {
      lib = {
        inherit
          defaultSystems
          eachSystem
          eachDefaultSystem
          printVersions
          ;
      };
    };
}
