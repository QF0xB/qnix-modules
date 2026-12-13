{
  environments = [ "nixos" ];

  persistence.root.directories = [ "/var/lib/accountctl" ];

  options =
    { lib, ... }:
    {
      package = lib.mkOption {
        type = lib.types.package;
        description = "Accountctl package to run (e.g. inputs.accountctl.packages.\${pkgs.stdenv.hostPlatform.system}.default).";
      };

      listen = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1:8731";
        description = "Bind host:port for Accountctl. Defaults strictly to loopback.";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 8731;
        description = "TCP port opened on allowedInterfaces when non-empty.";
      };

      allowedInterfaces = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Network interfaces on which the firewall allows inbound connections to Accountctl.";
      };

      publicOrigin = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Allowed public reverse-proxy origin, e.g. https://accounts.qf0xb.de.";
      };

      authHeader = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Trusted Forward-Auth header asserted by the reverse proxy (e.g. Remote-User).";
      };

      authUser = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Expected authenticated username when authHeader is configured.";
      };

      aiUrl = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Optional local/private OpenAI-compatible or Ollama endpoint URL.";
      };

      environmentFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = ''
          Optional systemd EnvironmentFile containing secrets such as
          SIMPLELOGIN_API_KEY, ACCOUNTCTL_BACKUP_PASSPHRASE, and ACCOUNTCTL_NOTIFY_TOKEN.
        '';
      };

      backup = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Run scheduled AES-256-GCM encrypted SQLite backups into /var/lib/accountctl/backups.";
        };

        calendar = lib.mkOption {
          type = lib.types.str;
          default = "daily";
          description = "systemd OnCalendar schedule for encrypted backups.";
        };

        retain = lib.mkOption {
          type = lib.types.ints.positive;
          default = 14;
          description = "Number of recent encrypted .acctbak archives to retain.";
        };
      };

      notify = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Run scheduled zero-PII digest notifications via ntfy or Gotify.";
        };

        calendar = lib.mkOption {
          type = lib.types.str;
          default = "Mon *-*-* 09:00:00";
          description = "systemd OnCalendar schedule for digest notifications.";
        };
      };
    };

  nixos =
    {
      cfg,
      lib,
      ...
    }:
    let
      exe = lib.getExe cfg.package;
      envVars = {
        ACCOUNTCTL_LISTEN = cfg.listen;
      }
      // lib.optionalAttrs (cfg.publicOrigin != "") { ACCOUNTCTL_ORIGIN = cfg.publicOrigin; }
      // lib.optionalAttrs (cfg.authHeader != "") { ACCOUNTCTL_AUTH_HEADER = cfg.authHeader; }
      // lib.optionalAttrs (cfg.authUser != "") { ACCOUNTCTL_AUTH_USER = cfg.authUser; }
      // lib.optionalAttrs (cfg.aiUrl != "") { ACCOUNTCTL_AI_URL = cfg.aiUrl; };
    in
    {
      users.users.accountctl = {
        isSystemUser = true;
        group = "accountctl";
        home = "/var/lib/accountctl";
      };
      users.groups.accountctl = { };

      networking.firewall.interfaces = lib.genAttrs cfg.allowedInterfaces (_: {
        allowedTCPPorts = [ cfg.port ];
      });

      systemd.services.accountctl = {
        description = "Accountctl personal account & security hub";
        wantedBy = [ "multi-user.target" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        environment = envVars;
        serviceConfig = {
          User = "accountctl";
          Group = "accountctl";
          WorkingDirectory = "/var/lib/accountctl";
          StateDirectory = "accountctl";
          StateDirectoryMode = "0700";
          ExecStart = "${exe} serve /var/lib/accountctl/accountctl.db";
          Restart = "on-failure";
          RestartSec = 5;
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ReadWritePaths = [ "/var/lib/accountctl" ];
          RestrictAddressFamilies = [
            "AF_INET"
            "AF_INET6"
          ];
        }
        // lib.optionalAttrs (cfg.environmentFile != null) {
          EnvironmentFile = cfg.environmentFile;
        };
      };

      systemd.services.accountctl-backup = lib.mkIf cfg.backup.enable {
        description = "Accountctl encrypted SQLite backup";
        serviceConfig = {
          Type = "oneshot";
          User = "accountctl";
          Group = "accountctl";
          WorkingDirectory = "/var/lib/accountctl";
          ExecStart = "${exe} backup --retain ${toString cfg.backup.retain} /var/lib/accountctl/accountctl.db /var/lib/accountctl/backups";
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ReadWritePaths = [ "/var/lib/accountctl" ];
        }
        // lib.optionalAttrs (cfg.environmentFile != null) {
          EnvironmentFile = cfg.environmentFile;
        };
      };

      systemd.timers.accountctl-backup = lib.mkIf cfg.backup.enable {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = cfg.backup.calendar;
          Persistent = true;
        };
      };

      systemd.services.accountctl-notify = lib.mkIf cfg.notify.enable {
        description = "Accountctl zero-PII digest notification";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        serviceConfig = {
          Type = "oneshot";
          User = "accountctl";
          Group = "accountctl";
          WorkingDirectory = "/var/lib/accountctl";
          ExecStart = "${exe} notify /var/lib/accountctl/accountctl.db";
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ReadOnlyPaths = [ "/var/lib/accountctl" ];
        }
        // lib.optionalAttrs (cfg.environmentFile != null) {
          EnvironmentFile = cfg.environmentFile;
        };
      };

      systemd.timers.accountctl-notify = lib.mkIf cfg.notify.enable {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = cfg.notify.calendar;
          Persistent = true;
        };
      };
    };
}
