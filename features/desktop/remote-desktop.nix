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
      };

      client = {
        enable = lib.mkEnableOption "Moonlight remote desktop client";

        package = lib.mkOption {
          type = lib.types.package;
          default = pkgs.moonlight-qt;
          description = "Moonlight client package to install.";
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
          pkgs.hyprland
          pkgs.jq
        ];
        text = ''
          cmd="''${1:-status}"
          case "$cmd" in
            on)
              mode="''${2:-1920x1080@60}"
              scale="''${3:-1}"
              output="$(hyprctl monitors -j | jq -r '.[] | select(.name | startswith("HEADLESS-")) | .name' | head -n 1)"
              if [[ -z "$output" ]]; then
                hyprctl output create headless >/dev/null
                sleep 0.3
                output="$(hyprctl monitors -j | jq -r '.[] | select(.name | startswith("HEADLESS-")) | .name' | head -n 1)"
              fi
              if [[ -z "$output" ]]; then
                printf 'qnix-remote-display: failed to create headless output\n' >&2
                exit 1
              fi
              hyprctl keyword monitor "$output,$mode,auto,$scale" >/dev/null
              printf 'Active headless output: %s (%s, scale %s)\n' "$output" "$mode" "$scale"
              ;;
            off)
              mapfile -t outputs < <(hyprctl monitors -j | jq -r '.[] | select(.name | startswith("HEADLESS-")) | .name')
              for output in "''${outputs[@]}"; do
                hyprctl output remove "$output" >/dev/null
                printf 'Removed headless output: %s\n' "$output"
              done
              ;;
            status)
              hyprctl monitors -j | jq -r '.[] | "\(.name): \(.width)x\(.height)@\(.refreshRate) scale=\(.scale)"'
              ;;
            *)
              printf 'Usage: qnix-remote-display <on [WxH@Hz] [scale] | off | status>\n' >&2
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
          cfg.host.settings
        ];
      };

      networking.firewall.interfaces = lib.genAttrs cfg.host.allowedInterfaces (_: {
        allowedTCPPorts = sunshineTcpPorts;
        allowedUDPPorts = sunshineUdpPorts;
      });

      environment.systemPackages = lib.optional cfg.host.headlessHelper remoteDisplayHelper;
    };

  home =
    { cfg, lib, ... }:
    {
      home.packages = lib.optional cfg.client.enable cfg.client.package;
    };
}
