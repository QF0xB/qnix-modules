{
  features.nixos = [
    "security.openssh"
    "system.remote-unlock"
    "desktop.remote-desktop"
  ];

  defaults.desktop.remote-desktop.host.enable = true;
}
