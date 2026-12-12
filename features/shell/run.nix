{
  environments = [
    "integrated-home"
    "standalone-home"
  ];

  home =
    { context, pkgs, ... }:
    let
      inherit (context.nix-index-database.overlays.nix-index pkgs pkgs) nix-index-with-db;
    in
    {
      home.packages = [
        (pkgs.writeShellApplication {
          name = "run";
          runtimeInputs = [
            nix-index-with-db
            pkgs.fzf
          ];
          text = ''
            if [[ $# -eq 0 || "$1" == --help || "$1" == -h ]]; then
              printf 'Usage: run <command | flake#package> [args...]\n'
              exit 0
            fi

            program=$1
            shift
            export NIXPKGS_ALLOW_UNFREE=1
            if [[ "$program" == *'#'* ]]; then
              exec nix run --impure -- "$program" "$@"
            fi

            matches=$(nix-locate --minimal --at-root --whole-name --type x --type s "/bin/$program")

            # Prefer the same-name package, or the canonical provider of netstat,
            # over toolboxes and wrappers that also ship the executable.
            preferred=$program
            if [[ "$program" == netstat ]]; then
              preferred=net-tools
            fi
            while IFS= read -r candidate; do
              if [[ "''${candidate%.*}" == "$preferred" ]]; then
                matches=$candidate
                break
              fi
            done <<< "$matches"

            if [[ "$matches" == *$'\n'* ]]; then
              if [[ ! -t 2 ]]; then
                printf 'Multiple packages provide %s:\n%s\n' "$program" "$matches" >&2
                exit 1
              fi
              matches=$(fzf --prompt='Package> ' <<< "$matches")
            fi

            # The index may omit unfree packages. Try the command as a package attribute.
            exec nix shell --impure "nixpkgs#''${matches:-$program}" --command "$program" "$@"
          '';
        })
      ];
    };
}
