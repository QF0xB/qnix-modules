{
  environments = [
    "nixos"
    "integrated-home"
    "standalone-home"
  ];

  persistence.users."*".directories = [
    ".config/sunshine"
    ".config/Moonlight Game Streaming Project"
  ];

  options =
    { lib, pkgs, ... }:
    {
      host = {
        enable = lib.mkEnableOption "Sunshine low-latency remote desktop host";

        port = lib.mkOption {
          type = lib.types.port;
          default = 47989;
          description = "Base port for Sunshine; companion TCP/UDP ports are derived from this port.";
        };

        capSysAdmin = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Grant CAP_SYS_ADMIN to Sunshine for DRM/KMS hardware capture on Wayland/NVIDIA.";
        };

        autoStart = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Start the Sunshine user service automatically with graphical-session.target.";
        };

        allowedInterfaces = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ "wt0" ];
          description = "Network interfaces on which the firewall allows inbound Sunshine/Moonlight traffic.";
        };

        openFirewall = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Whether to open Sunshine ports globally on all interfaces.";
        };

        settings = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = { };
          description = "Extra settings written to sunshine.conf. Leave empty to keep Sunshine's web UI editable.";
        };

        headlessHelper = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Install the qnix-remote-display helper for creating/removing Hyprland headless outputs.";
        };

        autoResolution = {
          enable = lib.mkEnableOption "automatic Hyprland virtual display matching Moonlight client resolution and FPS";

          outputName = lib.mkOption {
            type = lib.types.str;
            default = "SUNSHINE";
            description = "Fixed Hyprland headless output name created for Moonlight sessions and captured by Sunshine.";
          };

          scale = lib.mkOption {
            type = lib.types.str;
            default = "1";
            description = "Hyprland scale applied to the virtual Moonlight output.";
          };

          layout = lib.mkOption {
            type = lib.types.enum [
              "extend"
              "primary"
              "exclusive"
            ];
            default = "extend";
            description = ''
              How the virtual Moonlight output relates to physical monitors while streaming.
              extend: add it as an extra screen. primary: move all workspaces onto it and back on disconnect.
              exclusive: like primary, and disable physical monitors until the stream ends.
              Override at runtime with `qnix-remote-display layout <mode>`.
            '';
          };
        };
      };

      client = {
        enable = lib.mkEnableOption "Moonlight remote desktop client";

        package = lib.mkOption {
          type = lib.types.package;
          default = pkgs.moonlight-qt;
          description = "Moonlight client package to install.";
        };

        fullscreenRule = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Add a Hyprland window rule forcing Moonlight streaming windows fullscreen.";
        };

        targets = lib.mkOption {
          type = lib.types.attrsOf (
            lib.types.submodule (
              { name, ... }:
              {
                options = {
                  commandName = lib.mkOption {
                    type = lib.types.str;
                    default = "${name}-connect";
                    description = "Name of the installed cold-boot + connect CLI command.";
                  };

                  host = lib.mkOption {
                    type = lib.types.str;
                    description = "Moonlight/Sunshine hostname or NetBird FQDN (e.g. qpcv2.qf0xb.local).";
                  };

                  app = lib.mkOption {
                    type = lib.types.str;
                    default = "Desktop";
                    description = "Sunshine application name launched directly in Moonlight.";
                  };

                  sunshinePort = lib.mkOption {
                    type = lib.types.port;
                    default = 47984;
                    description = "TCP port probed on the Sunshine host to detect when streaming is ready.";
                  };

                  pikvmSshHost = lib.mkOption {
                    type = lib.types.str;
                    default = "pikvm";
                    description = "SSH host alias for the PiKVM Wake-on-LAN and jump bridge.";
                  };

                  pikvmUrl = lib.mkOption {
                    type = lib.types.nullOr lib.types.str;
                    default = null;
                    description = "Optional PiKVM Web UI URL opened when --open-pikvm is passed.";
                  };

                  initrdSshHost = lib.mkOption {
                    type = lib.types.str;
                    description = "SSH host alias for initrd LUKS unlock (e.g. qpcv2-initrd).";
                  };

                  lanHost = lib.mkOption {
                    type = lib.types.str;
                    default = name;
                    description = "Target LAN hostname or IP as resolved on PiKVM.";
                  };

                  initrdPort = lib.mkOption {
                    type = lib.types.port;
                    default = 2222;
                    description = "TCP port for initrd SSH on the target LAN host.";
                  };

                  wolMac = lib.mkOption {
                    type = lib.types.nullOr lib.types.str;
                    default = null;
                    description = "Optional Ethernet MAC address for Wake-on-LAN; when null, read from kvmd.wol.mac on PiKVM.";
                  };
                };
              }
            )
          );
          default = { };
          description = "Named remote desktop targets that get an automated cold-boot (WoL -> initrd SSH -> fullscreen Moonlight) command.";
        };
      };
    };

  nixos =
    {
      cfg,
      lib,
      pkgs,
      ...
    }:
    let
      basePort = cfg.host.port;
      sunshineTcpPorts = map (offset: basePort + offset) [
        (-5)
        0
        1
        21
      ];
      sunshineUdpPorts = map (offset: basePort + offset) [
        9
        10
        11
        13
        21
      ];

      remoteDisplayHelper = pkgs.writeShellApplication {
        name = "qnix-remote-display";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.hyprland
          pkgs.jq
        ];
        text = ''
          ensure_hypr_env() {
            if [[ -n "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
              return 0
            fi
            local runtime_dir="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
            local candidate
            for candidate in "$runtime_dir"/hypr/*; do
              if [[ -S "$candidate/.socket.sock" ]]; then
                export HYPRLAND_INSTANCE_SIGNATURE="''${candidate##*/}"
                return 0
              fi
            done
            printf 'qnix-remote-display: no active Hyprland instance found\n' >&2
            return 1
          }

          create_and_configure() {
            local name="$1"
            local mode="$2"
            local scale="$3"
            local expected_w="''${4:-}"
            local expected_h="''${5:-}"

            ensure_hypr_env

            if ! hyprctl monitors all -j | jq -e --arg name "$name" 'any(.[]; .name == $name)' >/dev/null; then
              hyprctl output create headless "$name" >/dev/null
              local created=0
              for _ in $(seq 1 20); do
                if hyprctl monitors -j | jq -e --arg name "$name" 'any(.[]; .name == $name)' >/dev/null; then
                  created=1
                  break
                fi
                sleep 0.1
              done
              if [[ "$created" -ne 1 ]]; then
                printf 'qnix-remote-display: failed to create headless output %s\n' "$name" >&2
                return 1
              fi
            fi

            hypr_lua eval "hl.monitor({ output = \"$name\", mode = \"$mode\", position = \"auto\", scale = \"$scale\" })"

            if [[ -n "$expected_w" && -n "$expected_h" ]]; then
              for _ in $(seq 1 15); do
                if hyprctl monitors -j | jq -e --arg name "$name" --argjson w "$expected_w" --argjson h "$expected_h" \
                  'any(.[]; .name == $name and .width == $w and .height == $h)' >/dev/null; then
                  break
                fi
                sleep 0.1
              done
            fi

            hypr_lua dispatch "hl.dsp.focus({ monitor = \"$name\" })" || true
            printf 'Active headless output: %s (%s, scale %s)\n' "$name" "$mode" "$scale"
          }

          # Hyprland's Lua config mode: `hyprctl dispatch`/`eval` take Lua, and `hyprctl keyword` is gone.
          # hyprctl exits 0 on Lua warnings, so treat any reply other than "ok" as a failure.
          hypr_lua() {
            local reply
            if ! reply="$(hyprctl "$1" "$2" 2>&1)"; then
              printf 'qnix-remote-display: hyprctl %s failed: %s\n' "$1" "$reply" >&2
              return 1
            fi
            if [[ "$reply" != ok ]]; then
              printf 'qnix-remote-display: hyprctl %s: %s\n' "$1" "$reply" >&2
              return 1
            fi
          }

          state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/qnix-remote-display"

          effective_layout() {
            local default="$1"
            if [[ -f "$state_dir/layout" ]]; then
              cat "$state_dir/layout"
            else
              printf '%s\n' "$default"
            fi
          }

          # Runs before the stream output exists, because creating it moves focus onto it.
          remember_focus() {
            local name="$1"
            ensure_hypr_env
            mkdir -p "$state_dir"
            hyprctl activeworkspace -j | jq -r '.id' > "$state_dir/focused"
            # What each monitor showed, focused monitor last, so restore_layout ends on it.
            hyprctl monitors -j \
              | jq -r --arg name "$name" '[.[] | select(.name != $name and .activeWorkspace.id > 0)]
                  | sort_by(.focused) | .[] | .activeWorkspace.id' \
              > "$state_dir/active"
          }

          apply_layout() {
            local name="$1"
            local layout="$2"
            mkdir -p "$state_dir"
            rm -f "$state_dir/workspaces" "$state_dir/disabled" "$state_dir/rules"
            case "$layout" in
              primary|exclusive)
                # Show the workspace in use before the stream, or else the first one with windows.
                local active target
                active="$(cat "$state_dir/focused" 2>/dev/null || true)"
                target="$(hyprctl workspaces -j | jq -r --arg active "$active" --arg name "$name" '
                  [.[] | select(.id > 0 and .monitor != $name and .windows > 0)]
                  | (map(select((.id | tostring) == $active)) + sort_by(.id)) | .[0].id // empty')"
                if [[ -z "$target" && "$active" =~ ^[0-9]+$ && "$active" -gt 0 ]]; then
                  target="$active"
                fi
                hyprctl workspaces -j \
                  | jq -r --arg name "$name" '.[] | select(.id > 0 and .monitor != $name) | "\(.id) \(.monitor)"' \
                  > "$state_dir/workspaces"
                # Workspace rules pin workspaces to physical monitors, so workspaces opened during the
                # stream would land off-screen. Point them at the stream; restore_layout reloads the config.
                local ws
                while read -r ws; do
                  hypr_lua eval "hl.workspace_rule({ workspace = \"$ws\", monitor = \"$name\" })" || true
                done < <(hyprctl workspacerules -j \
                  | jq -r --arg name "$name" '.[] | select((.monitor // "") != "" and .monitor != $name) | .workspaceString')
                touch "$state_dir/rules"
                local id monitor
                while read -r id monitor; do
                  hypr_lua dispatch "hl.dsp.workspace.move({ workspace = \"$id\", monitor = \"$name\" })" || true
                done < "$state_dir/workspaces"
                if [[ -n "$target" ]]; then
                  hypr_lua dispatch "hl.dsp.focus({ workspace = \"$target\" })" || true
                fi
                ;;
            esac
            if [[ "$layout" == exclusive ]]; then
              hyprctl monitors -j | jq -r --arg name "$name" '.[] | select(.name != $name) | .name' > "$state_dir/disabled"
              local output
              while read -r output; do
                hypr_lua eval "hl.monitor({ output = \"$output\", disabled = true })"
              done < "$state_dir/disabled"
            fi
            hypr_lua dispatch "hl.dsp.focus({ monitor = \"$name\" })" || true
          }

          restore_layout() {
            if [[ -s "$state_dir/disabled" ]]; then
              local output
              while read -r output; do
                hypr_lua eval "hl.monitor({ output = \"$output\", disabled = false })" || true
              done < "$state_dir/disabled"
            fi
            if [[ -s "$state_dir/disabled" || -e "$state_dir/rules" ]]; then
              # Restores the configured monitor layout and workspace rules.
              hyprctl reload >/dev/null
            fi
            if [[ -e "$state_dir/rules" ]]; then
              # Each workspace goes back to where it was before the stream, or to its rule's monitor
              # if it was opened during the stream.
              touch "$state_dir/workspaces"
              local id monitor
              while read -r id monitor; do
                hypr_lua dispatch "hl.dsp.workspace.move({ workspace = \"$id\", monitor = \"$monitor\" })" 2>/dev/null \
                  || printf 'qnix-remote-display: could not move workspace %s back to %s\n' "$id" "$monitor" >&2
              done < <(jq -rn \
                --rawfile saved "$state_dir/workspaces" \
                --argjson workspaces "$(hyprctl workspaces -j)" \
                --argjson rules "$(hyprctl workspacerules -j)" \
                --argjson monitors "$(hyprctl monitors -j)" '
                  ($saved | split("\n") | map(select(length > 0) | split(" ") | {key: .[0], value: .[1]}) | from_entries) as $before
                  | ($rules | map(select((.monitor // "") != "") | {key: .workspaceString, value: .monitor}) | from_entries) as $pinned
                  | ($monitors | map(.name)) as $present
                  | $workspaces[] | select(.id > 0) | (.id | tostring) as $id
                  | ($before[$id] // $pinned[$id]) as $to
                  | select($to != null and $to != .monitor and ($present | index($to)))
                  | "\($id) \($to)"')
              if [[ -s "$state_dir/active" ]]; then
                while read -r id; do
                  hypr_lua dispatch "hl.dsp.focus({ workspace = \"$id\" })" 2>/dev/null || true
                done < "$state_dir/active"
              fi
            fi
            rm -f "$state_dir/workspaces" "$state_dir/disabled" "$state_dir/rules" "$state_dir/active" "$state_dir/focused"
          }

          remove_output() {
            local name="$1"
            ensure_hypr_env
            if hyprctl monitors all -j | jq -e --arg name "$name" 'any(.[]; .name == $name)' >/dev/null; then
              hyprctl output remove "$name" >/dev/null
              printf 'Removed headless output: %s\n' "$name"
            fi
          }

          cmd="''${1:-status}"
          case "$cmd" in
            sunshine-start)
              name="''${2:-SUNSHINE}"
              scale="''${3:-1}"
              width="''${SUNSHINE_CLIENT_WIDTH:-1920}"
              height="''${SUNSHINE_CLIENT_HEIGHT:-1080}"
              fps="''${SUNSHINE_CLIENT_FPS:-60}"
              remember_focus "$name"
              create_and_configure "$name" "''${width}x''${height}@''${fps}" "$scale" "$width" "$height"
              apply_layout "$name" "$(effective_layout "''${4:-extend}")"
              ;;
            sunshine-stop)
              name="''${2:-SUNSHINE}"
              ensure_hypr_env
              if [[ -s "$state_dir/disabled" ]]; then
                restore_layout
                remove_output "$name"
              else
                remove_output "$name"
                restore_layout
              fi
              ;;
            layout)
              case "''${2:-}" in
                extend|primary|exclusive)
                  mkdir -p "$state_dir"
                  printf '%s\n' "$2" > "$state_dir/layout"
                  printf 'Layout for the next stream: %s\n' "$2"
                  ;;
                reset)
                  rm -f "$state_dir/layout"
                  printf 'Layout override removed; using the NixOS default.\n'
                  ;;
                "")
                  if [[ -f "$state_dir/layout" ]]; then
                    printf 'Layout override: %s\n' "$(cat "$state_dir/layout")"
                  else
                    printf 'No layout override; using the NixOS default.\n'
                  fi
                  ;;
                *)
                  printf 'Usage: qnix-remote-display layout [extend|primary|exclusive|reset]\n' >&2
                  exit 2
                  ;;
              esac
              ;;
            on)
              mode="''${2:-1920x1080@60}"
              scale="''${3:-1}"
              name="''${4:-SUNSHINE}"
              create_and_configure "$name" "$mode" "$scale"
              ;;
            off)
              ensure_hypr_env
              if [[ -n "''${2:-}" ]]; then
                remove_output "$2"
              else
                mapfile -t outputs < <(hyprctl monitors all -j | jq -r '.[] | select(.name == "SUNSHINE" or (.name | startswith("HEADLESS-"))) | .name')
                for output in "''${outputs[@]}"; do
                  hyprctl output remove "$output" >/dev/null
                  printf 'Removed headless output: %s\n' "$output"
                done
              fi
              ;;
            status)
              ensure_hypr_env
              hyprctl monitors -j | jq -r '.[] | "\(.name): \(.width)x\(.height)@\(.refreshRate) scale=\(.scale)"'
              ;;
            *)
              printf 'Usage: qnix-remote-display <on [WxH@Hz] [scale] [name] | off [name] | status | layout [extend|primary|exclusive|reset] | sunshine-start [name] [scale] [layout] | sunshine-stop [name]>\n' >&2
              exit 2
              ;;
          esac
        '';
      };
    in
    lib.mkIf cfg.host.enable {
      services.sunshine = {
        enable = true;
        openFirewall = cfg.host.openFirewall;
        capSysAdmin = cfg.host.capSysAdmin;
        autoStart = cfg.host.autoStart;
        settings = lib.mkMerge [
          { port = cfg.host.port; }
          (lib.mkIf cfg.host.autoResolution.enable {
            capture = lib.mkDefault "wlr";
            output_name = lib.mkDefault cfg.host.autoResolution.outputName;
            global_prep_cmd = lib.mkDefault (
              builtins.toJSON [
                {
                  do = "${lib.getExe remoteDisplayHelper} sunshine-start ${cfg.host.autoResolution.outputName} ${cfg.host.autoResolution.scale} ${cfg.host.autoResolution.layout}";
                  undo = "${lib.getExe remoteDisplayHelper} sunshine-stop ${cfg.host.autoResolution.outputName}";
                }
              ]
            );
          })
          cfg.host.settings
        ];
      };

      networking.firewall.interfaces = lib.genAttrs cfg.host.allowedInterfaces (_: {
        allowedTCPPorts = sunshineTcpPorts;
        allowedUDPPorts = sunshineUdpPorts;
      });

      environment.systemPackages = lib.optional (
        cfg.host.headlessHelper || cfg.host.autoResolution.enable
      ) remoteDisplayHelper;
    };

  home =
    {
      cfg,
      config,
      lib,
      pkgs,
      ...
    }:
    let
      mkConnectScript =
        name: target:
        pkgs.writeShellApplication {
          name = target.commandName;
          runtimeInputs = [
            cfg.client.package
            pkgs.coreutils
            pkgs.netcat-openbsd
            pkgs.openssh
            pkgs.xdg-utils
          ];
          text = ''
            host=${lib.escapeShellArg target.host}
            app=${lib.escapeShellArg target.app}
            sunshine_port=${lib.escapeShellArg (toString target.sunshinePort)}
            pikvm_ssh=${lib.escapeShellArg target.pikvmSshHost}
            pikvm_url=${lib.escapeShellArg (if target.pikvmUrl == null then "" else target.pikvmUrl)}
            initrd_ssh=${lib.escapeShellArg target.initrdSshHost}
            lan_host=${lib.escapeShellArg target.lanHost}
            initrd_port=${lib.escapeShellArg (toString target.initrdPort)}
            wol_mac=${lib.escapeShellArg (if target.wolMac == null then "" else target.wolMac)}

            open_pikvm=0
            wol_only=0
            for arg in "$@"; do
              case "$arg" in
                --open-pikvm|--pikvm)
                  open_pikvm=1
                  ;;
                --wol-only)
                  wol_only=1
                  ;;
                -h|--help)
                  printf 'Usage: %s [--open-pikvm] [--wol-only]\n' "$0"
                  exit 0
                  ;;
                *)
                  printf 'Unknown option: %s\n' "$arg" >&2
                  printf 'Usage: %s [--open-pikvm] [--wol-only]\n' "$0" >&2
                  exit 2
                  ;;
              esac
            done

            if nc -z -w 1 "$host" "$sunshine_port" 2>/dev/null; then
              printf '==> %s is already online (Sunshine ready on :%s)\n' "$host" "$sunshine_port"
            else
              if [[ "$open_pikvm" -eq 1 && -n "$pikvm_url" ]]; then
                xdg-open "$pikvm_url" >/dev/null 2>&1 &
              fi

              printf '==> Checking %s via %s (sending Wake-on-LAN if powered off)...\n' "$lan_host" "$pikvm_ssh"
              set +e
              ssh -o ConnectTimeout=10 "$pikvm_ssh" python3 - "$lan_host" "$initrd_port" "$wol_mac" <<'PYEOF'
            import re
            import socket
            import sys
            import time

            lan_host = sys.argv[1]
            initrd_port = int(sys.argv[2])
            mac = sys.argv[3] if len(sys.argv) > 3 else ""

            def tcp_open(host, port, timeout=1.0):
                try:
                    with socket.create_connection((host, port), timeout=timeout):
                        return True
                except OSError:
                    return False

            if tcp_open(lan_host, initrd_port, 1.0):
                print(f"    {lan_host}:{initrd_port} (initrd SSH) is already listening.")
                sys.exit(0)

            if tcp_open(lan_host, 22, 1.0):
                print(f"    {lan_host}:22 (stage-2 SSH) is already up; skipping initrd unlock.")
                sys.exit(2)

            if not mac:
                try:
                    text = open("/etc/kvmd/override.yaml", encoding="utf-8").read()
                except OSError as exc:
                    sys.exit(f"Failed to read /etc/kvmd/override.yaml on PiKVM: {exc}")
                try:
                    import yaml
                    data = yaml.safe_load(text) or {}
                    mac = ((data.get("kvmd") or {}).get("wol") or {}).get("mac") or ""
                except Exception:
                    mac = ""
                if not mac:
                    match = re.search(
                        r"wol:\s*(?:\n\s*#[^\n]*)*\n\s+mac:\s*[\"']?([0-9a-fA-F]{2}(?::[0-9a-fA-F]{2}){5})",
                        text,
                    )
                    if not match:
                        sys.exit("Could not find kvmd.wol.mac in /etc/kvmd/override.yaml on PiKVM")
                    mac = match.group(1)

            packet = b"\xff" * 6 + bytes.fromhex(mac.replace(":", "")) * 16
            src_ip = None
            try:
                lan_ip = socket.gethostbyname(lan_host)
                with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
                    probe.connect((lan_ip, 9))
                    src_ip = probe.getsockname()[0]
            except OSError:
                src_ip = None

            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
                sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
                if src_ip:
                    sock.bind((src_ip, 0))
                sock.sendto(packet, ("255.255.255.255", 9))

            print(f"    Sent Wake-on-LAN magic packet to {mac}; waiting for {lan_host}:{initrd_port}...")
            sys.stdout.flush()

            deadline = time.monotonic() + 90.0
            while time.monotonic() < deadline:
                if tcp_open(lan_host, initrd_port, 1.0):
                    print(f"    {lan_host}:{initrd_port} is ready for LUKS unlock.")
                    sys.exit(0)
                if tcp_open(lan_host, 22, 1.0):
                    print(f"    {lan_host}:22 came up without initrd prompt.")
                    sys.exit(2)
                time.sleep(1.0)

            sys.exit(f"Timed out waiting for {lan_host}:{initrd_port} after Wake-on-LAN")
            PYEOF
              pikvm_rc=$?
              set -e

              if [[ "$pikvm_rc" -eq 0 ]]; then
                printf '==> Connecting to %s for LUKS unlock...\n' "$initrd_ssh"
                set +e
                ssh -t -o ServerAliveInterval=2 -o ServerAliveCountMax=3 "$initrd_ssh"
                set -e
              elif [[ "$pikvm_rc" -ne 2 ]]; then
                exit "$pikvm_rc"
              fi

              printf '==> Waiting for Sunshine on %s:%s...\n' "$host" "$sunshine_port"
              ready=0
              for _ in $(seq 1 120); do
                if nc -z -w 1 "$host" "$sunshine_port" 2>/dev/null; then
                  ready=1
                  break
                fi
                sleep 1
              done
              if [[ "$ready" -ne 1 ]]; then
                printf 'Timed out waiting for Sunshine on %s:%s\n' "$host" "$sunshine_port" >&2
                exit 1
              fi
            fi

            if [[ "$wol_only" -eq 1 ]]; then
              printf '==> %s is online and ready.\n' "$host"
              exit 0
            fi

            printf '==> Starting fullscreen Moonlight stream to %s (%s)...\n' "$host" "$app"
            exec moonlight stream --display-mode fullscreen --capture-system-keys fullscreen "$host" "$app"
          '';
        };

      connectScriptsByName = lib.mapAttrs mkConnectScript cfg.client.targets;
      connectScripts = lib.attrValues connectScriptsByName;
      connectDesktopItems = lib.mapAttrsToList (
        name: target:
        pkgs.makeDesktopItem {
          name = target.commandName;
          desktopName = "Connect to ${name}";
          comment = "Wake, unlock, and open fullscreen Moonlight stream to ${target.host}";
          exec = lib.getExe connectScriptsByName.${name};
          icon = "moonlight";
          terminal = true;
          categories = [
            "Network"
            "RemoteAccess"
          ];
        }
      ) cfg.client.targets;
    in
    {
      home.packages =
        lib.optional cfg.client.enable cfg.client.package
        ++ lib.optionals cfg.client.enable (connectScripts ++ connectDesktopItems);

      wayland.windowManager.hyprland.settings.window_rule =
        lib.mkIf
          (
            cfg.client.enable
            && cfg.client.fullscreenRule
            && (config.wayland.windowManager.hyprland.enable or false)
          )
          [
            {
              name = "moonlight-stream-fullscreen";
              match = {
                class = "^(com\\.moonlight_stream\\.Moonlight|Moonlight)$";
                title = "^.+ - Moonlight$";
              };
              fullscreen = true;
            }
          ];
    };
}
