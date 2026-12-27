{
  environments = [
    "integrated-home"
    "standalone-home"
  ];

  requires.home = [
    "desktop.xdg-folders"
    "dev.git"
  ];

  home =
    {
      config,
      context,
      lib,
      pkgs,
      osConfig ? null,
      ...
    }:
    let
      mcpInput = lib.attrByPath [ "mcp-servers-nix" ] null context;
      mcpPkgs = if mcpInput == null then pkgs else pkgs.extend mcpInput.overlays.default;
      evaluated =
        if mcpInput == null then
          { config.settings.servers = { }; }
        else
          mcpInput.lib.evalModule mcpPkgs {
            flavor = "claude";

            programs = {
              # Current library documentation; works without an API key.
              context7.enable = true;
              filesystem = {
                enable = true;
                args = [ config.xdg.userDirs.projects ];
              };
              git = {
                enable = true;
                package = mcpPkgs.callPackage ../../packages/mcp-server-git.nix { };
              };
              github.enable = true;
            }
            // lib.optionalAttrs (osConfig != null) {
              nixos = {
                enable = true;
                package = mcpPkgs.callPackage ../../packages/mcp-nixos.nix { };
              };
            };
          };
      servers = evaluated.config.settings.servers or { };
      githubServer = servers.github or null;
      githubMcp = lib.optionalString (githubServer != null) (
        pkgs.writeShellScriptBin "qnix-github-mcp-server" ''
          if ! token="$(${config.programs.gh.package}/bin/gh auth token)"; then
            echo "qnix GitHub MCP: authenticate gh before starting an AI coding agent" >&2
            exit 1
          fi

          export GITHUB_PERSONAL_ACCESS_TOKEN="$token"
          exec ${lib.escapeShellArgs ([ githubServer.command ] ++ githubServer.args)}
        ''
      );
      codegraph = pkgs.callPackage ../../packages/codegraph-mcp.nix { };
      codegraphMcp = pkgs.writeShellApplication {
        name = "qnix-codegraph-mcp";
        runtimeInputs = [
          pkgs.git
          codegraph
        ];
        text = ''
          if project_root="$(git rev-parse --show-toplevel 2>/dev/null)"; then
            cd "$project_root"
          fi

          exec codegraph serve --mcp
        '';
      };
    in
    {
      programs.mcp.servers =
        servers
        // {
          # Remote server; authenticates through OAuth on first use.
          cloudflare = {
            url = "https://mcp.cloudflare.com/mcp";
          };
          codegraph = {
            command = "${codegraphMcp}/bin/qnix-codegraph-mcp";
          };
          # Self-hosted n8n instance MCP server; authenticates through OAuth on
          # first use.
          n8n = {
            url = "https://n8n.qf0xb.de/mcp-server/http";
          };
        }
        // lib.optionalAttrs (githubServer != null) {
          github = githubServer // {
            command = "${githubMcp}/bin/qnix-github-mcp-server";
            args = [ ];
          };
        };

      programs.mcp.enable = true;
    };
}
