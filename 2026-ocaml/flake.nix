# Dev shell for the 2026 AOC OCaml tree. Used via .envrc (direnv), so
# `cd`ing in here puts ocaml/dune/etc. on PATH automatically — no opam
# switch needed, unlike the setup described in the README.
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      # Default nixpkgs OCaml set (currently 5.5.2). The README's opam
      # switch says 5.2.0; the code builds fine on 5.5, but pin the set
      # explicitly here if a future compiler bump breaks a dependency:
      # e.g. pkgs.ocamlPackages_5_3 (or whatever snapshot you want).
      ocamlPackages = pkgs.ocamlPackages;
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = with ocamlPackages; [
          ocaml
          dune_3

          # lib/dune depends on msat.sat
          msat

          # REPL + tooling (utop needs to match the compiler)
          utop
          ocamlformat
          ocaml-lsp
        ];
      };

      # `nix fmt`
      formatter.${system} = pkgs.nixfmt;
    };
}
