{
  environments = [ "nixos" ];

  options =
    { lib, ... }:
    {
      ports = lib.mkOption {
        type = lib.types.listOf lib.types.port;
        default = [ 22 ];
        description = "TCP ports on which the OpenSSH daemon listens.";
      };

      allowedInterfaces = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "wt0" ];
        description = "Network interfaces on which the firewall allows inbound SSH connections.";
      };

      openFirewall = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to open SSH ports on all network interfaces.";
      };

      permitRootLogin = lib.mkOption {
        type = lib.types.enum [
          "no"
          "prohibit-password"
          "yes"
        ];
        default = "no";
        description = "Root login policy passed to OpenSSH.";
      };

      passwordAuthentication = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to allow password and keyboard-interactive SSH authentication.";
      };

      allowAgentForwarding = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to allow SSH agent forwarding.";
      };

      persistHostKey = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to store the Ed25519 host key under /persist when impermanence is enabled.";
      };
    };

  nixos =
    {
      cfg,
      config,
      lib,
      ...
    }:
    let
      impermanenceEnabled = lib.attrByPath [ "qnix" "storage" "impermanence" "enable" ] false config;
      usePersistedKey = cfg.persistHostKey && impermanenceEnabled;
    in
    {
      services.openssh = {
        enable = true;
        ports = cfg.ports;
        openFirewall = cfg.openFirewall;

        hostKeys = lib.mkIf usePersistedKey [
          {
            path = "/persist/etc/ssh/ssh_host_ed25519_key";
            type = "ed25519";
          }
        ];

        settings = {
          PermitRootLogin = cfg.permitRootLogin;
          PasswordAuthentication = cfg.passwordAuthentication;
          KbdInteractiveAuthentication = cfg.passwordAuthentication;
          AllowAgentForwarding = if cfg.allowAgentForwarding then "yes" else "no";
        };
      };

      networking.firewall.interfaces = lib.genAttrs cfg.allowedInterfaces (_: {
        allowedTCPPorts = cfg.ports;
      });
    };
}
