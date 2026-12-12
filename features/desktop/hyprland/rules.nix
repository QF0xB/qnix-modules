{
  environments = [
    "integrated-home"
    "standalone-home"
  ];

  requires.home = [ "desktop.hyprland" ];

  options =
    { lib, ... }:
    {
      additionalRules = lib.mkOption {
        type = lib.types.listOf lib.types.attrs;
        default = [ ];
        description = "Additional native Hyprland Lua window rules.";
      };
    };

  home =
    { cfg, ... }:
    {
      wayland.windowManager.hyprland.settings.window_rule = [
        {
          name = "modal-dialogs";
          match.modal = true;
          float = true;
          center = true;
          max_size = "monitor_w*0.9 monitor_h*0.9";
          dim_around = true;
          stay_focused = true;
        }
        {
          name = "file-dialogs";
          match.title = "^(Open File|Open Folder|Save File|Choose File|Choose Folder|File Upload|Open|Save|Select File|Select Folder).*$";
          float = true;
          center = true;
          size = "monitor_w*0.75 monitor_h*0.75";
          max_size = "monitor_w*0.9 monitor_h*0.9";
        }
        {
          name = "portal-dialogs";
          match.class = "^(xdg-desktop-portal-gtk|org\.freedesktop\.impl\.portal\.desktop\.gtk)$";
          float = true;
          center = true;
          size = "monitor_w*0.75 monitor_h*0.75";
          max_size = "monitor_w*0.9 monitor_h*0.9";
        }
        {
          name = "authentication-dialogs";
          match.title = "^(Authentication Required|Permission required).*$";
          float = true;
          center = true;
          stay_focused = true;
        }
        {
          name = "authentication-prompters";
          match.class = "^(pinentry-|gcr-prompter|polkit-gnome-authentication-agent-1|org\\.freedesktop\\.PolicyKit1\\.AuthenticationAgent).*$";
          stay_focused = true;
          float = true;
          center = true;
          dim_around = true;
        }
        {
          name = "polkit-prompter-capture";
          match.class = "^(polkit-gnome-authentication-agent-1|org\\.freedesktop\\.PolicyKit1\\.AuthenticationAgent).*$";
          no_screen_share = true;
        }
        {
          name = "picture-in-picture";
          match.title = "^(Picture-in-Picture|Picture in picture)$";
          float = true;
          pin = true;
          keep_aspect_ratio = true;
          no_blur = true;
          no_shadow = true;
          size = "30% 30%";
          move = "(monitor_w-(window_w+21)) 58";
        }
        {
          name = "calculator";
          match.class = "^(qalculate-gtk|org.gnome.Calculator)$";
          float = true;
          center = true;
          size = "520 620";
        }
        {
          name = "pavucontrol";
          match.class = "^(org\\.pulseaudio\\.)?pavucontrol$";
          float = true;
          center = true;
          size = "900 650";
        }
        {
          name = "blueman";
          match.class = "^\\.?blueman-manager(-wrapped)?$";
          float = true;
          center = true;
          size = "900 650";
        }
        {
          name = "networkmanager-editor";
          match.class = "^(nm-connection-editor)$";
          float = true;
          center = true;
          size = "900 650";
        }
        {
          name = "yubico-authenticator";
          match.class = "^(yubioath-flutter|com\.yubico\.yubioath)$";
          float = true;
          center = false;
          size = "460 600";
          max_size = "monitor_w*0.9 monitor_h*0.85";
          move = "60 (monitor_h-window_h-20)";
          no_screen_share = true;
        }
        {
          name = "wireshark-dialogs";
          match = {
            class = "^(org\\.wireshark\\.Wireshark|[Ww]ireshark)$";
            title = "^Wireshark · .+$";
          };
          float = true;
          center = true;
          max_size = "monitor_w*0.9 monitor_h*0.9";
        }
        {
          name = "seahorse";
          match.class = "^(org\.gnome\.Seahorse|seahorse)$";
          float = true;
          center = true;
          size = "900 650";
          no_screen_share = true;
        }
        {
          name = "steam-friends";
          match = {
            class = "^steam$";
            title = "^(Friends List|Steam Friends List).*$";
          };
          float = true;
          size = "420 900";
          move = "(monitor_w-(window_w+24)) (monitor_h*0.12)";
          focus_on_activate = false;
        }
        {
          name = "tag-terminals";
          match.class = "^(foot|footclient|ghostty|kitty|Alacritty)$";
          tag = "+term";
        }
        {
          name = "tag-editors";
          match = {
            class = "^(code|Code|codium|Codium|cursor|Cursor)$";
            float = false;
          };
          tag = "+code";
        }
        {
          name = "tag-jetbrains";
          match = {
            class = "^jetbrains-.*$";
            float = false;
          };
          tag = "+code";
        }
        {
          name = "tag-browsers";
          match.class = "^(brave-origin|brave|Brave|brave-browser|Brave-browser|google-chrome|Google-chrome)$";
          tag = "+browser";
        }
        {
          name = "tag-music";
          match.class = "^(tidal-hifi)$";
          tag = "+music";
        }
        {
          name = "tag-file-managers";
          match.class = "^(nemo|thunar)$";
          tag = "+files";
        }
        {
          name = "tag-bitwarden";
          match.class = "^([Bb]itwarden)$";
          tag = "+passwords";
          no_screen_share = true;
        }
        {
          name = "tag-messengers";
          match.class = "^(signal|discord|element|Element|element-desktop)$";
          tag = "+messenger";
        }
        {
          name = "obsidian-settings";
          match.class = "^(obsidian|md\\.obsidian\\.Obsidian)$";
          match.title = "^Settings - .* - Obsidian.*$";
          float = true;
          center = true;
        }
        {
          name = "tag-notes";
          match.class = "^(obsidian|md\\.obsidian\\.Obsidian)$";
          tag = "+notes";
        }
        {
          name = "tag-obs";
          match.class = "^(obs|com\\.obsproject\\.Studio)$";
          tag = "+obs";
        }
        {
          name = "code-workspace";
          match.tag = "code";
          workspace = "1";
        }
        {
          name = "terminal-workspace";
          match.tag = "term";
          workspace = "2";
        }
        {
          name = "browser-workspace";
          match.tag = "browser";
          workspace = "3";
        }
        {
          name = "files-workspace";
          match.tag = "files";
          workspace = "9";
        }
        {
          name = "yazi-workspace";
          match.class = "^(yazi)$";
          workspace = "9";
        }
        {
          name = "music-workspace";
          match.tag = "music";
          workspace = "special:music";
        }
        {
          name = "scratchpad-workspace";
          match.class = "^(scratchpad)$";
          workspace = "special:scratch";
        }
        {
          name = "opencode-scratch-workspace";
          match.class = "^(opencode-scratch)$";
          workspace = "special:scratch";
        }
        {
          name = "messenger-workspace";
          match.tag = "messenger";
          workspace = "special:messenger";
        }
        {
          name = "notes-workspace";
          match.tag = "notes";
          workspace = "special:notes";
        }
        {
          name = "obs-workspace";
          match.tag = "obs";
          workspace = "special:obs";
        }
        {
          name = "passwords-workspace";
          match.tag = "passwords";
          workspace = "special:secrets";
        }
      ]
      ++ cfg.additionalRules;

      wayland.windowManager.hyprland.extraConfig = ''
        local credentialPromptCapture = hl.window_rule({
          name = "credential-prompt-capture",
          match = { class = "^(pinentry-|gcr-prompter).*$" },
          no_screen_share = true,
        })

        local function syncCredentialPromptCapture()
          local hide = hl.get_monitor("SUNSHINE") == nil
          if credentialPromptCapture:is_enabled() ~= hide then
            credentialPromptCapture:set_enabled(hide)
          end
        end

        hl.on("monitor.layout_changed", syncCredentialPromptCapture)
        syncCredentialPromptCapture()
      '';
    };
}
