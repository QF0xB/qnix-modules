{
  environments = [
    "nixos"
    "integrated-home"
    "standalone-home"
  ];

  requires.home = [ "security.gpg" ];

  persistence.users."*".directories = [
    ".config/git"
    ".config/gh"
  ];

  options =
    { lib, ... }:
    {
      lfs = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether Git LFS is enabled.";
      };

      signing = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether Git signs commits by default.";
      };

      signingFormat = lib.mkOption {
        type = lib.types.nullOr (
          lib.types.enum [
            "openpgp"
            "ssh"
            "x509"
          ]
        );
        default = null;
        description = "Optional Git signing format (openpgp, ssh, or x509).";
      };

      signingKey = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional key used for Git commit signing (GPG key ID, SSH key path, or literal SSH key prefixed with key::).";
      };

      allowedSigners = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Allowed signers lines written to a declarative file for Git SSH signature verification.";
      };

      allowedSignersFile = lib.mkOption {
        type = lib.types.nullOr (lib.types.either lib.types.str lib.types.path);
        default = null;
        description = "Path to an existing Git SSH allowed-signers file. Mutually exclusive with allowedSigners.";
      };

      userName = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Git user name.";
      };

      userEmail = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Git user email address.";
      };

      aliases = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Git aliases.";
      };

      extraConfig = lib.mkOption {
        type = lib.types.attrs;
        default = {
          push.autoSetupRemote = true;
        };
        description = "Additional Git configuration.";
      };

      githubTokenPath = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Runtime path to a GitHub token file used by the gh wrapper.";
      };

      githubSshIdentityFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Runtime path to an SSH private key for github.com. When null, no GitHub SSH configuration is generated.";
      };

      githubSshIdentitiesOnly = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether GitHub SSH authentication uses only explicitly configured identities instead of offering unrelated agent keys. Applies when githubSshIdentityFile is set.";
      };
    };

  nixos =
    { ... }:
    { };

  home =
    {
      cfg,
      lib,
      osConfig ? null,
      pkgs,
      ...
    }:
    let
      fromOsConfig =
        name:
        if osConfig == null then
          cfg.${name}
        else
          lib.attrByPath [ "qnix" "dev" "git" name ] cfg.${name} osConfig;
      signing = fromOsConfig "signing";
      signingFormat = fromOsConfig "signingFormat";
      signingKey = fromOsConfig "signingKey";
      allowedSigners = fromOsConfig "allowedSigners";
      allowedSignersFile = fromOsConfig "allowedSignersFile";
      githubTokenPath = fromOsConfig "githubTokenPath";
      githubSshIdentityFile = fromOsConfig "githubSshIdentityFile";
      githubSshIdentitiesOnly = fromOsConfig "githubSshIdentitiesOnly";
      userName = fromOsConfig "userName";
      userEmail = fromOsConfig "userEmail";
      resolvedAllowedSignersFile =
        if allowedSignersFile != null then
          allowedSignersFile
        else if allowedSigners != [ ] then
          pkgs.writeText "git-allowed-signers" (lib.concatStringsSep "\n" allowedSigners + "\n")
        else
          null;
      # Non-login agent environments such as Paseo may not inherit SSH_AUTH_SOCK.
      # Fall back to gpg-agent's SSH socket when present so YubiKey SSH signing still works.
      sshSigner = pkgs.writeShellScript "qnix-git-ssh-keygen" ''
        if [ -z "''${SSH_AUTH_SOCK:-}" ]; then
          runtime_dir="''${XDG_RUNTIME_DIR:-/run/user/$(${lib.getExe' pkgs.coreutils "id"} -u)}"
          gpg_ssh_sock="$runtime_dir/gnupg/S.gpg-agent.ssh"
          if [ -S "$gpg_ssh_sock" ]; then
            export SSH_AUTH_SOCK="$gpg_ssh_sock"
          fi
        fi
        exec ${lib.getExe' pkgs.openssh "ssh-keygen"} "$@"
      '';
      ghPackage =
        if githubTokenPath == null then
          pkgs.gh
        else
          pkgs.writeShellScriptBin "gh" ''
            export GH_TOKEN="$(<${lib.escapeShellArg githubTokenPath})"
            exec ${pkgs.gh}/bin/gh "$@"
          '';
    in
    {
      assertions = [
        {
          assertion = !(allowedSigners != [ ] && allowedSignersFile != null);
          message = "qnix.dev.git.allowedSigners and qnix.dev.git.allowedSignersFile cannot both be set.";
        }
      ];

      programs.git = {
        enable = true;
        lfs.enable = cfg.lfs;
        settings = lib.recursiveUpdate cfg.extraConfig (
          {
            user =
              { }
              // lib.optionalAttrs (userName != null) { name = userName; }
              // lib.optionalAttrs (userEmail != null) { email = userEmail; };
          }
          // lib.optionalAttrs (cfg.aliases != { }) { alias = cfg.aliases; }
          // lib.optionalAttrs (resolvedAllowedSignersFile != null) {
            gpg.ssh.allowedSignersFile = toString resolvedAllowedSignersFile;
          }
        );
        signing = {
          key = signingKey;
          signByDefault = signing;
        }
        // lib.optionalAttrs (signingFormat != null) {
          format = signingFormat;
        }
        // lib.optionalAttrs (signingFormat == "ssh") {
          signer = toString sshSigner;
        };
      };

      programs.gh = {
        enable = true;
        package = ghPackage;
        settings.git_protocol = "ssh";
      };

      programs.ssh = lib.mkIf (githubSshIdentityFile != null) {
        enable = true;
        enableDefaultConfig = lib.mkDefault false;
        settings."github.com" = {
          IdentityFile = githubSshIdentityFile;
          IdentitiesOnly = githubSshIdentitiesOnly;
        };
      };
    };
}
