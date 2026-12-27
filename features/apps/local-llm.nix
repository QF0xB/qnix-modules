{
  environments = [ "nixos" ];

  persistence.root.cache.directories = [ "/var/lib/ollama" ];

  nixos =
    { lib, pkgs, ... }:
    {
      services.ollama = {
        enable = true;
        package = pkgs.callPackage ../../packages/ollama-vulkan.nix { };
        user = "ollama";
      };

      systemd.services.ollama.serviceConfig = {
        # DynamicUser would move the mounted state directory into /var/lib/private.
        DynamicUser = lib.mkForce false;
        # ReadWritePaths requires the models directory before Ollama can start.
        StateDirectory = lib.mkAfter [ "ollama/models" ];
      };
    };
}
