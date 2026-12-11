{
  environments = [ "nixos" ];

  options =
    { lib, ... }:
    {
      ssh = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to run an OpenSSH daemon inside systemd-initrd for remote LUKS unlock.";
        };

        port = lib.mkOption {
          type = lib.types.port;
          default = 2222;
          description = "TCP port for the initrd SSH daemon (kept distinct from stage-2 SSH to avoid known_hosts conflicts).";
        };

        hostKeys = lib.mkOption {
          type = lib.types.listOf (lib.types.either lib.types.str lib.types.path);
          default = [ "/persist/etc/ssh/initrd_ssh_host_mldsa44_ed25519_key" ];
          description = "Dedicated PQC initrd SSH host key paths copied into the initrd at switch time via boot.initrd.secrets.";
        };

        authorizedKeys = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "SSH public keys authorized to log into initrd as root to unlock LUKS.";
        };
      };

      nicModules = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "igc"
          "igb"
          "e1000e"
          "r8169"
          "atlantic"
          "tg3"
        ];
        description = "Ethernet kernel modules made available in initrd for remote unlock networking.";
      };

      wakeOnLan = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Ethernet Wake-on-LAN magic packets.";
      };
    };

  nixos =
    {
      cfg,
      config,
      lib,
      pkgs,
      ...
    }:
    let
      askPasswordAgent = lib.getExe' config.boot.initrd.systemd.package "systemd-tty-ask-password-agent";
      wolScript = pkgs.writeShellApplication {
        name = "qnix-wol-arm";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.ethtool
          pkgs.gnugrep
        ];
        text = ''
          for dev in /sys/class/net/*; do
            [[ -d "$dev/device" ]] || continue
            [[ ! -d "$dev/wireless" ]] || continue
            [[ "$(cat "$dev/type")" == "1" ]] || continue
            iface="$(basename "$dev")"
            if ethtool "$iface" 2>/dev/null | grep -qE 'Supports Wake-on:.*g'; then
              ethtool -s "$iface" wol g || true
            fi
          done
        '';
      };
    in
    {
      boot.initrd = lib.mkIf cfg.ssh.enable {
        availableKernelModules = cfg.nicModules;

        network = {
          enable = true;
          flushBeforeStage2 = true;
          ssh = {
            enable = true;
            port = cfg.ssh.port;
            hostKeys = cfg.ssh.hostKeys;
            authorizedKeys = cfg.ssh.authorizedKeys;
          };
        };

        systemd = {
          network = {
            enable = true;
            wait-online.enable = false;
            networks."10-remote-unlock" = {
              matchConfig.Type = "ether";
              networkConfig.DHCP = "yes";
            };
          };

          storePaths = [ askPasswordAgent ];
          contents."/etc/profile".text = ''
            if [ -t 0 ]; then
              ${askPasswordAgent} --watch
            fi
          '';
        };
      };

      # Ordered before systemd's 99-default.link (systemd applies the first matching .link file).
      systemd.network.links."10-qnix-wol" = lib.mkIf cfg.wakeOnLan {
        matchConfig.Type = "ether";
        linkConfig.WakeOnLan = "magic";
      };

      systemd.services.qnix-wol = lib.mkIf cfg.wakeOnLan {
        description = "Arm Ethernet Wake-on-LAN magic packet support";
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = lib.getExe wolScript;
        };
      };

      # NetworkManager's integer bitmask 64 corresponds to NM_SETTING_WIRED_WAKE_ON_LAN_MAGIC.
      networking.networkmanager.settings.connection."ethernet.wake-on-lan" = lib.mkIf (
        cfg.wakeOnLan && config.networking.networkmanager.enable
      ) 64;

      environment.systemPackages = lib.optional cfg.wakeOnLan pkgs.ethtool;
    };
}
