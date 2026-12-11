{
  features = {
    nixos = [ "desktop.remote-desktop" ];
    home = [ "desktop.remote-desktop" ];
  };

  defaults.desktop.remote-desktop.client.enable = true;
}
