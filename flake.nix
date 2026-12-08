{
  description = "crevice — function extents and resolved names from the compiler's output (.cmt), for Chicomecoatl";

  inputs = {
    # The same nixpkgs revision as chicomecoatl's, xipe_totec's and tezcatl's
    # flake.nix: one pin keeps the same OCaml (a .cmt is read only by the
    # OCaml that wrote it) and the same Elixir/OTP across the tools.
    nixpkgs.url = "github:NixOS/nixpkgs/6201e203d09599479a3b3450ed24fa81537ebc4e";
  };

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      ocamlPackages = pkgs.ocamlPackages;
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        buildInputs = with ocamlPackages; [ ocaml dune_3 findlib ocaml-lsp ocamlformat yojson ];

        shellHook = ''
          echo "crevice dev shell" >&2
        '';
      };
    };
}
