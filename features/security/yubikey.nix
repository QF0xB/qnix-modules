{
  environments = [ "nixos" ];

  options =
    {
      isGraphical,
      lib,
      ...
    }:
    {
      gui = lib.mkOption {
        type = lib.types.bool;
        default = isGraphical;
        description = "Whether to install the YubiKey graphical management tools.";
      };

      touchDetector = lib.mkOption {
        type = lib.types.bool;
        default = isGraphical;
        description = "Whether to notify when a YubiKey operation is waiting for a touch.";
      };

      login = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to allow YubiKey authentication for login.";
      };

      sudo = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to allow YubiKey authentication for sudo.";
      };

      polkit = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to allow YubiKey authentication for polkit prompts.";
      };

      autoLock = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to mark YubiKey removal events for systemd handling.";
      };

      u2f = {
        mappings = lib.mkOption {
          type = lib.types.attrsOf (lib.types.listOf lib.types.str);
          default = { };
          description = "PAM U2F mappings keyed by username.";
        };

        cue = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether PAM U2F should prompt the user to touch the key.";
        };

        origin = lib.mkOption {
          type = lib.types.str;
          default = "pam://yubi";
          description = "Origin value passed to PAM U2F.";
        };
      };

      usbip = {
        export = {
          enable = lib.mkEnableOption "exporting a local YubiKey over USB/IP for remote Moonlight sessions";

          interface = lib.mkOption {
            type = lib.types.str;
            default = "wt0";
            description = "Network interface on which the firewall allows USB/IP connections.";
          };

          port = lib.mkOption {
            type = lib.types.port;
            default = 3240;
            description = "TCP port on which usbipd listens.";
          };
        };

        import = {
          enable = lib.mkEnableOption "importing a remote YubiKey over USB/IP via vhci-hcd";

          peers = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "Remote hosts (e.g. NetBird FQDNs) polled for exported Yubico USB/IP devices.";
          };

          port = lib.mkOption {
            type = lib.types.port;
            default = 3240;
            description = "TCP port on remote USB/IP exporters.";
          };

          pollIntervalSeconds = lib.mkOption {
            type = lib.types.int;
            default = 3;
            description = "Seconds between peer checks when no remote YubiKey is attached.";
          };
        };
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
      u2fEnabled = cfg.login || cfg.sudo || cfg.polkit;
      usbipExportEnabled = cfg.usbip.export.enable;
      usbipImportEnabled = cfg.usbip.import.enable;
      usbipAny = usbipExportEnabled || usbipImportEnabled;
      usbipPkg = config.boot.kernelPackages.usbip;

      authFile = pkgs.writeText "qnix-yubikey-u2f-mappings" (
        lib.concatStringsSep "\n" (
          lib.mapAttrsToList (
            username: mappings: "${username}:${lib.concatStringsSep ":" mappings}"
          ) cfg.u2f.mappings
        )
      );

      usbipBindScript = pkgs.writeShellApplication {
        name = "qnix-yubikey-usbip-bind";
        runtimeInputs = [
          usbipPkg
          pkgs.gawk
        ];
        text = ''
          state_file="/run/qnix-yubikey-usbip/busids"
          : > "$state_file"
          mapfile -t busids < <(usbip list -p -l | awk -F'[=#]' '$4 ~ /^1050:/ { print $2 }')
          if [[ ''${#busids[@]} -eq 0 ]]; then
            printf 'qnix-yubikey-usbip: no YubiKey (1050:*) plugged in\n' >&2
            exit 1
          fi
          for busid in "''${busids[@]}"; do
            usbip bind -b "$busid"
            printf '%s\n' "$busid" >> "$state_file"
          done
        '';
      };

      usbipUnbindScript = pkgs.writeShellApplication {
        name = "qnix-yubikey-usbip-unbind";
        runtimeInputs = [
          usbipPkg
          pkgs.gawk
        ];
        text = ''
          state_file="/run/qnix-yubikey-usbip/busids"
          if [[ -f "$state_file" ]]; then
            while IFS= read -r busid; do
              [[ -n "$busid" ]] && usbip unbind -b "$busid" || true
            done < "$state_file"
            rm -f "$state_file"
          else
            while IFS= read -r busid; do
              [[ -n "$busid" ]] && usbip unbind -b "$busid" || true
            done < <(usbip list -p -l | awk -F'[=#]' '$4 ~ /^1050:/ { print $2 }')
          fi
        '';
      };

      yubikeyShareHelper = pkgs.writeShellApplication {
        name = "qnix-yubikey-share";
        runtimeInputs = [
          pkgs.systemd
          pkgs.libnotify
        ];
        text = ''
          unit="qnix-yubikey-usbip-export.service"
          notify() {
            if [[ -n "''${DISPLAY:-''${WAYLAND_DISPLAY:-}}" ]]; then
              notify-send "YubiKey Passthrough" "$1" || true
            fi
            printf '%s\n' "$1"
          }

          cmd="''${1:-status}"
          case "$cmd" in
            on|start)
              if systemctl start "$unit"; then
                notify "Sharing YubiKey over USB/IP (detached locally)."
              else
                notify "Failed to share YubiKey. Check that a YubiKey is plugged in."
                exit 1
              fi
              ;;
            off|stop)
              systemctl stop "$unit"
              notify "Stopped sharing YubiKey (restored locally)."
              ;;
            toggle)
              if systemctl is-active --quiet "$unit"; then
                systemctl stop "$unit"
                notify "Stopped sharing YubiKey (restored locally)."
              elif systemctl start "$unit"; then
                notify "Sharing YubiKey over USB/IP (detached locally)."
              else
                notify "Failed to share YubiKey. Check that a YubiKey is plugged in."
                exit 1
              fi
              ;;
            status)
              if systemctl is-active --quiet "$unit"; then
                printf 'active (YubiKey shared over USB/IP)\n'
              else
                printf 'inactive (YubiKey local)\n'
              fi
              ;;
            *)
              printf 'Usage: qnix-yubikey-share <on|off|toggle|status>\n' >&2
              exit 2
              ;;
          esac
        '';
      };

      yubikeyShareDesktop = pkgs.makeDesktopItem {
        name = "qnix-yubikey-share";
        desktopName = "Toggle YubiKey Passthrough";
        comment = "Share or reclaim local YubiKey over NetBird USB/IP for Moonlight";
        exec = "${lib.getExe yubikeyShareHelper} toggle";
        icon = "security-high";
        categories = [
          "System"
          "Utility"
        ];
      };

      usbipImportWatcher = pkgs.writeShellApplication {
        name = "qnix-yubikey-usbip-watch";
        runtimeInputs = [
          usbipPkg
          pkgs.coreutils
          pkgs.gawk
          pkgs.gnugrep
        ];
        text = ''
          port=${lib.escapeShellArg (toString cfg.usbip.import.port)}
          interval=${lib.escapeShellArg (toString cfg.usbip.import.pollIntervalSeconds)}
          peers=(${lib.concatMapStringsSep " " lib.escapeShellArg cfg.usbip.import.peers})

          while true; do
            if ! usbip port 2>/dev/null | grep -qi '(1050:'; then
              for peer in "''${peers[@]}"; do
                if timeout 1 bash -c 'exec 3<>"/dev/tcp/$1/$2"' _ "$peer" "$port" 2>/dev/null; then
                  busid="$(usbip --tcp-port "$port" list -r "$peer" 2>/dev/null | awk '/\(1050:[0-9a-fA-F]{4}\)/ { sub(/:$/, "", $1); print $1; exit }')"
                  if [[ -n "$busid" ]]; then
                    if usbip --tcp-port "$port" attach -r "$peer" -b "$busid"; then
                      printf 'Attached remote YubiKey %s from %s:%s\n' "$busid" "$peer" "$port"
                      break
                    fi
                  fi
                fi
              done
            fi
            sleep "$interval"
          done
        '';
      };
    in
    {
      assertions = [
        {
          assertion = !u2fEnabled || cfg.u2f.mappings != { };
          message = "qnix.security.yubikey.u2f.mappings must be set when login, sudo or polkit authentication is enabled.";
        }
        {
          assertion = !usbipImportEnabled || cfg.usbip.import.peers != [ ];
          message = "qnix.security.yubikey.usbip.import.peers must be non-empty when USB/IP import is enabled.";
        }
      ];

      boot.kernelModules =
        lib.optional usbipAny "usbip-core"
        ++ lib.optional usbipExportEnabled "usbip-host"
        ++ lib.optional usbipImportEnabled "vhci-hcd";

      services.pcscd.enable = true;
      hardware.gpgSmartcards.enable = true;
      services.udev.packages = [ pkgs.yubikey-personalization ];

      services.udev.extraRules = lib.mkAfter (
        lib.optionalString cfg.autoLock ''
          ACTION=="remove", ENV{ID_BUS}=="usb", ENV{ID_VENDOR_ID}=="1050", ENV{ID_VENDOR}=="Yubico", TAG+="systemd"
        ''
      );

      environment.systemPackages =
        lib.optionals cfg.gui [ pkgs.yubioath-flutter ]
        ++ lib.optional cfg.touchDetector pkgs.yubikey-touch-detector
        ++ lib.optional u2fEnabled pkgs.pam_u2f
        ++ lib.optional usbipAny usbipPkg
        ++ lib.optionals usbipExportEnabled [
          yubikeyShareHelper
          yubikeyShareDesktop
        ];

      networking.firewall.interfaces = lib.mkIf usbipExportEnabled {
        ${cfg.usbip.export.interface}.allowedTCPPorts = [ cfg.usbip.export.port ];
      };

      security.polkit.extraConfig = lib.mkIf usbipExportEnabled (
        lib.mkAfter ''
          polkit.addRule(function(action, subject) {
            if (action.id == "org.freedesktop.systemd1.manage-units" &&
                action.lookup("unit") == "qnix-yubikey-usbip-export.service" &&
                subject.local && subject.active && subject.isInGroup("wheel")) {
              return polkit.Result.YES;
            }
          });
        ''
      );

      systemd.services =
        lib.optionalAttrs usbipExportEnabled {
          qnix-yubikey-usbip-export = {
            description = "Export local YubiKey over USB/IP for remote sessions";
            after = [ "network-online.target" ];
            wants = [ "network-online.target" ];
            serviceConfig = {
              Type = "simple";
              RuntimeDirectory = "qnix-yubikey-usbip";
              ExecStartPre = lib.getExe usbipBindScript;
              ExecStart = "${usbipPkg}/bin/usbipd --tcp-port ${toString cfg.usbip.export.port}";
              ExecStopPost = lib.getExe usbipUnbindScript;
            };
          };
        }
        // lib.optionalAttrs usbipImportEnabled {
          qnix-yubikey-usbip-import = {
            description = "Auto-attach remote YubiKey over USB/IP from trusted peers";
            after = [ "network-online.target" ];
            wants = [ "network-online.target" ];
            wantedBy = [ "multi-user.target" ];
            serviceConfig = {
              Type = "simple";
              ExecStart = lib.getExe usbipImportWatcher;
              Restart = "always";
              RestartSec = 5;
            };
          };
        };

      systemd.user.services.yubikey-touch-detector = lib.mkIf cfg.touchDetector {
        description = "Notify when a YubiKey operation is waiting for a touch";
        wantedBy = [ "graphical-session.target" ];
        path = [ pkgs.gnupg ];
        serviceConfig = {
          ExecStart = "${pkgs.yubikey-touch-detector}/bin/yubikey-touch-detector --notify";
          Restart = "on-failure";
        };
      };

      security.pam.u2f = {
        # The global switch is the default for every PAM service's u2f.enable,
        # which would turn the key on for su, swaylock, run0 and every other
        # service. Only the services below opt in.
        enable = false;
        control = "sufficient";
        settings = {
          cue = cfg.u2f.cue;
          origin = cfg.u2f.origin;
          authfile = authFile;
        };
      };

      # Login services put password before pam_u2f so GNOME Keyring receives the
      # password even when the YubiKey is plugged in; empty submissions fall
      # through to U2F touch. Non-login elevation prompts (sudo, polkit-1) keep
      # nixpkgs' rule order ahead of the password.
      security.pam.services = lib.mapAttrs (
        name: serviceCfg:
        lib.mkIf serviceCfg.enable (
          {
            u2f.enable = true;
          }
          // lib.optionalAttrs serviceCfg.afterPassword {
            rules.auth.u2f.order = config.security.pam.services.${name}.rules.auth.unix.order + 10;
          }
        )
      ) {
        login = {
          enable = cfg.login;
          afterPassword = true;
        };
        sddm = {
          enable = cfg.login;
          afterPassword = true;
        };
        sudo = {
          enable = cfg.sudo;
          afterPassword = false;
        };
        polkit-1 = {
          enable = cfg.polkit;
          afterPassword = false;
        };
      };
    };
}
