# Feature Inventory

This document tracks the migration from the legacy modules to the QNix SDK
feature and profile model.

This is an intentionally approximate planning inventory. Confirm environment
support and dependencies before turning a row into a detailed contract. The
authoritative contract for an implemented feature is its descriptor under
`features/`.

All entries initially have status `planned`. Values marked with `?` require
confirmation.

## Boot and system

| Feature               | Likely environment | Profiles              | Dependencies | Persistence | Status   | Notes                               |
|-----------------------|--------------------|-----------------------|--------------|-------------|----------|-------------------------------------|
| `system.boot`         | NixOS              | `base`                | —            | —           | implemented | Bootloader, EFI, and ZFS support |
| `system.localisation` | NixOS              | `base`, `workstation` | —            | —           | finished | Locale, timezone, keyboard          |
| `system.packages`     | NixOS              | `base`                | —            | —           | planned  | Shared system packages              |
| `system.users`        | NixOS              | `base`                | —            | —           | implemented | User declarations and defaults      |
| `system.plymouth`     | NixOS              | `desktop`             | —            | —           | implemented | Boot splash and theme               |
| `system.remote-unlock` | NixOS             | `remote-host`         | —            | `/persist/etc/ssh/initrd_ssh_host_mldsa44_ed25519_key` | finished | Systemd-initrd PQC SSH LUKS unlock on port 2222 and Ethernet Wake-on-LAN |

## Shell and user environment

| Feature          | Likely environment | Profiles              | Dependencies | Persistence       | Status  | Notes                |
|------------------|--------------------|-----------------------|--------------|-------------------|---------|----------------------|
| `shell.fish`     | NixOS + integrated and standalone Home | `shell`, `base` | — | `.local/share/fish` | finished | Fish system support and Home Manager configuration; fzf, lsd, autopair, done, and sudope |
| `shell.packages` | Integrated + standalone Home | Client-selected | — | — | in progress | Shared helper shell packages |
| `shell.starship` | Integrated + standalone Home | `shell` | `shell.fish` | — | implemented | Compact Git-aware prompt configuration |
| `shell.zsh`      | NixOS + integrated and standalone Home | `shell`, `base` | — | `.zsh_history` | finished | Zsh fallback with completion, autosuggestions, and syntax highlighting |

## Hardware and power

| Feature                   | Likely environment | Profiles                | Dependencies    | Persistence | Status  | Notes                     |
|---------------------------|--------------------|-------------------------|-----------------|-------------|---------|---------------------------|
| `hardware.bluetooth`      | NixOS              | `workstation`, `laptop` | —               | —           | implemented | Bluetooth service, BlueZ settings, and optional Blueman GUI |
| `hardware.laptop`         | NixOS              | `laptop`                | —               | —           | implemented | Touchpad and lid/power-button behavior |
| `hardware.power-management` | NixOS              | `laptop`                | `hardware.laptop` | —           | implemented | UPower, power profiles, and CPU frequency policy |
| `hardware.thunderbolt`   | NixOS              | `laptop`, `workstation` | —                | —           | implemented | Bolt Thunderbolt authorization service |
| `hardware.nvidia`        | NixOS              | `nvidia`               | NVIDIA GPU       | —           | implemented | NVIDIA driver, DRM modesetting, graphics libraries, and selectable driver branch |

## Networking

| Feature                  | Likely environment | Profiles                        | Dependencies    | Persistence    | Status  | Notes                            |
|--------------------------|--------------------|---------------------------------|-----------------|----------------|---------|----------------------------------|
| `network.addressing`     | NixOS              | `base`                          | —               | —              | implemented | Hostname, interfaces, routes, DNS, and gateways |
| `network.firewall`       | NixOS              | Client-selected                | —               | —              | implemented | Firewall enablement, allowed ports, and ping policy |
| `network.networkmanager` | NixOS              | Client-selected                | —               | NetworkManager connections | implemented | NetworkManager service, plugins, unmanaged interfaces, and GUI applet |
| `network.tailscale`      | NixOS              | `base`, `workstation`, `laptop` | —               | Service state? | planned | VPN/service                      |
| `network.wireguard`      | NixOS              | `base`, `workstation`, `laptop` | `security.sops` | Keys/config?   | planned | VPN/service and secrets          |

## Security and identity

| Feature                  | Likely environment | Profiles                 | Dependencies   | Persistence    | Status  | Notes                            |
|--------------------------|--------------------|--------------------------|----------------|----------------|---------|----------------------------------|
| `security.polkit`        | NixOS              | Client-selected          | —              | —              | implemented | Polkit service and user power-action policy |
| `security.sops`          | NixOS              | `secrets`               | External sops-nix | `.config/sops` | implemented | Age-backed secret declarations and deployment |
| `security.gpg`           | NixOS + Home       | Client-selected          | —              | `.gnupg`       | implemented | GPG agent, pinentry, SSH-agent support, and public-key configuration |
| `security.openssh`       | NixOS              | `remote-host`            | —              | `/persist/etc/ssh/ssh_host_mldsa44_ed25519_key` | finished | Key-only PQC OpenSSH daemon (ML-DSA-44 + ML-KEM-768) with interface-scoped firewall and persisted host keys |
| `security.gnome-keyring` | NixOS              | Client-selected          | —              | `.local/share/keyrings` | implemented | GNOME Keyring service, PAM integration, and optional Seahorse |
| `security.yubikey`       | NixOS              | Client-selected          | `security.gpg` | U2F mappings and smart-card state | implemented | Optional YubiKey login, sudo, GPG smart-card, and context-aware GUI integration |

## Storage

| Feature                | Likely environment | Profiles               | Dependencies | Persistence          | Status  | Notes               |
|------------------------|--------------------|------------------------|--------------|----------------------|---------|---------------------|
| `persist`              | NixOS              | `base`, `impermanence` | —            | Option-only contract | implemented | Persistence schema  |
| `storage.impermanence` | NixOS              | `impermanence`         | `persist`    | Consumes `persist`   | implemented | Persistence backend |
| `storage.zfs`          | NixOS              | `base`                 | —            | Pool/system state    | finished | ZFS maintenance and optional impermanence root rollback |

## Desktop session

| Feature                               | Likely environment | Profiles   | Dependencies        | Persistence        | Status  | Notes                            |
|---------------------------------------|--------------------|------------|---------------------|--------------------|---------|----------------------------------|
| `desktop.displaymanager`              | NixOS              | Optional | `desktop.wayland`  | —                  | implemented | SDDM display manager and theme   |
| `desktop.noctalia-greeter`             | NixOS              | `hyprland` | `desktop.wayland`, `system.localisation` | `/var/lib/noctalia-greeter` | implemented | Noctalia login greeter through greetd |
| `desktop.remote-desktop`               | NixOS + Home       | `remote-host`, `remote-client` | — | `.config/sunshine`, `.config/Moonlight Game Streaming Project` | finished | Sunshine NVIDIA/Wayland remote host (wt0-scoped) and Moonlight client |
| `desktop.wayland`                     | NixOS + Home       | `hyprland` | `security.polkit`  | —                  | implemented | Wayland session, XWayland, and desktop portals |
| `desktop.hyprland`                    | NixOS + Home       | `hyprland` | `desktop.wayland`   | —                  | implemented | Main compositor                  |
| `desktop.hyprland.keybinds`           | Home               | `hyprland` | `desktop.hyprland`  | —                  | implemented | Hyprland keybindings             |
| `desktop.hyprland.monitors`           | NixOS + Home       | `hyprland` | `desktop.hyprland`  | Monitor files      | implemented | Monitor and workspace persistence |
| `desktop.hyprland.rules`              | Home               | `hyprland` | `desktop.hyprland`  | —                  | implemented | Hyprland window rules             |
| `desktop.hyprland.special-workspaces` | Home               | `hyprland` | `desktop.hyprland`  | —                  | implemented | Special workspace helper tooling  |
| `desktop.noctalia`                    | Home               | `hyprland` | `desktop.hyprland`, `desktop.terminal` | Shell state? | implemented | Noctalia v5 shell, screen locking, Polkit agent, and autostart |
| `desktop.sound`                       | NixOS + integrated Home | `hyprland` | —                   | `.local/state/wireplumber` | finished | PipeWire audio, playerctl, and optional graphical audio tools |
| `desktop.terminal`                    | Integrated + standalone Home | `hyprland` | —                   | — | finished | Foot terminal with an optional persistent server |
| `desktop.xdg-folders`                 | Integrated + standalone Home | `hyprland` | — | — | finished | Standard XDG directories plus the `Projects` directory |
| `desktop.clipboard`                   | Integrated + standalone Home | `hyprland` | `desktop.wayland` | — | finished | ClipHist clipboard history with image support |
| `desktop.screenshots`                 | Integrated + standalone Home | `hyprland` | `desktop.hyprland`, `desktop.xdg-folders` | — | finished | Grim and Slurp screenshots with save-and-copy bindings |
| `desktop.client-pr-notify`            | Home               | `hyprland` | `security.sops`     | `.local/state/qnix-client-pr-notify` | implemented | Opt-in GitHub PR notifications |

## Appearance and theming

| Feature             | Likely environment | Profiles     | Dependencies | Persistence  | Status  | Notes   |
|---------------------|--------------------|--------------|--------------|--------------|---------|---------|
| `appearance.fonts`  | NixOS + Home       | `base`       | —            | —            | implemented | Installs the default JetBrains Mono Nerd Font and custom font packages |
| `appearance.stylix` | NixOS + Home       | `appearance` | External Stylix module | Theme state? | implemented | Solarized Dark theme, cursor/icons, opacity, fonts, and optional wallpaper sync |

## Applications

| Feature             | Likely environment | Profiles                | Dependencies | Persistence        | Status  | Notes                                                            |
|---------------------|--------------------|-------------------------|--------------|--------------------|---------|------------------------------------------------------------------|
| `apps.antigravity`  | NixOS + integrated + standalone Home | `developer` | Home Manager Antigravity CLI module, `llm-agents.nix` | `.gemini` (auth, sessions, config), RTK history | implemented | Antigravity CLI (`agy`) with MCP servers, an RTK rewrite hook and always-on rules plugin, and the shared agent skills including codex-delegate and git-signing |
| `apps.browser`      | Integrated + standalone Home | `hyprland` | — | Browser profile | finished | Brave Origin browser package |
| `apps.file-manager` | Integrated + standalone Home | `hyprland` | `desktop.xdg-folders` | — | finished | Nemo with XDG directory pins; Yazi with Git, GVfs mounting, archive, trash, and navigation tooling |
| `apps.opencode`     | NixOS + integrated + standalone Home | `hyprland` | Home Manager OpenCode module, `llm-agents.nix` | OpenCode session, authentication data, installed skills | implemented | OpenCode with MCP servers, CodeGraph, RTK, Fence, and upstream Agent Browser, OfficeCLI, and PDFVision skills |
| `apps.paseo`        | NixOS + integrated + standalone Home | `hyprland` | Paseo flake NixOS module, desktop and CLI packages | Paseo application and CLI state | implemented | Paseo daemon, desktop client and CLI for orchestrating coding agents |
| `apps.bitwarden`    | NixOS + Home       | `personal`              | —            | Vault/config?      | planned | Package/config; package availability uncertain                   |
| `apps.music`        | NixOS + Home       | `hyprland`              | —            | `.config/tidal-hifi` | implemented | Tidal HiFi client with persisted profile state                  |
| `apps.notes`        | NixOS + Home       | `hyprland`              | —            | `.config/obsidian`  | implemented | Obsidian notes application                                      |
| `apps.novalist`     | NixOS + Home       | `hyprland`              | —            | `.config/Novalist`  | implemented | Novalist novel writing app; package vendored from nixpkgs#575378 until it merges |
| `apps.obs`          | NixOS + Home       | `hyprland`              | —            | `.config/obs-studio` | implemented | OBS Studio creator tooling                                      |
| `apps.social`       | NixOS + Home       | `hyprland`              | —            | `.config/Signal`, `.config/Element` | implemented | Signal Desktop and Element Desktop                              |

## Development tools

| Feature              | Likely environment | Profiles                   | Dependencies   | Persistence        | Status  | Notes                                          |
|----------------------|--------------------|----------------------------|----------------|--------------------|---------|------------------------------------------------|
| `dev.codex`          | NixOS + Home       | `developer`                | —              | Codex config?      | planned | Package/config                                 |
| `dev.vscode`         | Integrated + standalone Home | `hyprland`      | —              | Editor config      | implemented | Visual Studio Code |
| `dev.mcp`            | Integrated + standalone Home | `hyprland`      | `mcp-servers-nix`, `desktop.xdg-folders`, GitHub CLI | Server credentials? | implemented | Filesystem, Git, GitHub, NixOS, and CodeGraph MCP servers; GitHub reuses the active `gh` token and NixOS is host-only |
| `dev.ai-tools`       | NixOS + integrated + standalone Home | `developer` | `llm-agents.nix` | `.agentsview`, `.ctx` | implemented | Curated terminal tools plus `qnix-dev start|stop|restart|status` for the on-demand ctx indexer and local AgentsView UI |
| `dev.devenv`         | Integrated + standalone Home | Client-selected | — | — | finished | Devenv development environments                |
| `dev.direnv`         | NixOS + integrated and standalone Home | Client-selected | `shell.fish` | `.local/share/direnv` | finished | Direnv, nix-direnv, and Fish/Zsh shell integration |
| `dev.git`            | NixOS + integrated and standalone Home | Client-selected | `security.gpg` | `.config/git`, `.config/gh` | finished | Git, GitHub CLI (`gh`), GPG/SSH signing, Git LFS, and runtime-token authentication |
| `dev.jetbrains`      | NixOS + Home       | `developer`                | —              | IDE config         | planned | IDEs                                           |
| `dev.kubernetes-cli` | NixOS + Home       | `developer`                | —              | Kubernetes config  | planned | Local Kubernetes CLI tooling                   |
| `dev.nh`             | NixOS              | Client-selected            | —              | —                  | finished | Nix maintenance and optional periodic garbage collection |
| `dev.nixfmt`         | NixOS + integrated and standalone Home | Client-selected | — | — | finished | Nix formatting with nixfmt |
| `dev.nvf`            | NixOS + integrated and standalone Home | Client-selected | NVF Home Manager module | `.local/share/nvf` | implemented | Lean NVF editor configuration with Nix-focused language tooling |
| `dev.postman`        | NixOS + Home       | `developer`                | —              | Postman data       | planned | API tooling                                    |
| `dev.docker`         | NixOS + Home       | `developer`                | —              | `/var/lib/docker`? | planned | Local development containers                   |

## Pentesting

| Feature                | Likely environment | Profiles       | Dependencies           | Persistence | Status  | Notes                                                   |
|------------------------|--------------------|----------------|------------------------|-------------|---------|---------------------------------------------------------|
| `pentest.ghidra`       | NixOS + integrated and standalone Home | `pentesting` | — | `.ghidra`, `.config/ghidra`, `ghidra-projects` | implemented | Ghidra via `programs.ghidra` (gdb debugger integration) on NixOS, Home packages on standalone Home; ghidra-bin on JetBrains Runtime as a native Wayland client (`wayland`, `uiScale`) |
| `pentest.gpu-cracking` | NixOS              | `pentest-host` | GPU hardware           | —           | planned | Host-only GPU cracking tasks                            |
| `pentest.hash-testing` | NixOS              | `pentest-host` | `pentest.gpu-cracking` | —           | planned | Host-only hash testing                                  |
| `pentest.usb-access`   | NixOS              | `pentest-host` | —                      | —           | planned | Host-side USB/device access for passthrough and capture |
| `pentest.vms`          | NixOS              | `pentest-vms`  | libvirt, QEMU, SPICE   | `/var/lib/libvirt` | implemented | Kali VM host inventory and explicit creation helpers |

## Profiles

Profiles compose features into usable roles. The Kali VM is not represented by a
QNix profile: Kali provides its own operating system, desktop, and pentesting
tool suite.

| Profile        | Environment             | Includes                                                                     | Purpose                                 |
|----------------|-------------------------|------------------------------------------------------------------------------|-----------------------------------------|
| `base`         | NixOS                   | System, shell, networking, and storage foundation                            | Common host baseline                    |
| `developer`    | NixOS + standalone Home | Nix maintenance plus development and AI tooling                              | Reusable development environment        |
| `shell`        | NixOS + standalone Home | Fish, Starship, and Zsh                                                     | Reusable interactive shell environment  |
| `workstation`  | NixOS                   | `base`, hardware basics, NetworkManager, desktop security                    | General workstation                     |
| `laptop`       | NixOS                   | `workstation`, laptop, power, and Thunderbolt features                       | Physical laptop host                    |
| `desktop`      | NixOS                   | `workstation`, desktop session foundations, sound, terminal, and XDG folders | Graphical host baseline                 |
| `hyprland`     | NixOS + standalone Home | Wayland, Hyprland, display/session features                                  | Hyprland desktop environment            |
| `appearance`   | NixOS + standalone Home | Stylix and theming features                                                  | Optional appearance configuration       |
| `developer`    | NixOS + Home            | Development tools and local Docker                                           | Development environment                 |
| `editor`       | NixOS + Home            | NVF/editor features                                                          | Optional editor configuration           |
| `personal`     | NixOS + Home            | Personal applications                                                        | Personal user environment               |
| `creator`      | NixOS + Home            | OBS and creator applications                                                 | Creator workstation                     |
| `pentest-host` | NixOS                   | GPU cracking, hash testing, and USB access                                   | Host-only hardware-dependent pentesting |
| `impermanence` | NixOS                   | Persistence backend and `persist` contract                                   | Optional host storage policy            |

Kali’s own installation determines which pentesting packages are available.
Kali’s own installation determines which pentesting packages and desktop are
available. The selected Kali metapackage should be documented with the VM setup
rather than installed by QNix. If Home Manager is added to the VM later, it can
select ordinary profiles such as `hyprland` without introducing a VM-specific
QNix profile.

## Status values

- `planned` — identified but not started
- `implemented` — feature descriptor exists
- `finished` — evaluation coverage exists
