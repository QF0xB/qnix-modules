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
        description = "Whether to store the PQC hybrid ML-DSA-44 + Ed25519 host key under /persist when impermanence is enabled.";
      };

      pqcOnlyKex = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to restrict SSH key exchange to post-quantum hybrid algorithms (ML-KEM-768 / sntrup761).";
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
      hostKeyPath =
        if cfg.persistHostKey && impermanenceEnabled then
          "/persist/etc/ssh/ssh_host_mldsa44_ed25519_key"
        else
          "/etc/ssh/ssh_host_mldsa44_ed25519_key";
    in
    {
      services.openssh = {
        enable = true;
        ports = cfg.ports;
        openFirewall = cfg.openFirewall;

        hostKeys = [
          {
            path = hostKeyPath;
            type = "mldsa44-ed25519";
          }
        ];

        settings = {
          PermitRootLogin = cfg.permitRootLogin;
          PasswordAuthentication = cfg.passwordAuthentication;
          KbdInteractiveAuthentication = cfg.passwordAuthentication;
          AllowAgentForwarding = if cfg.allowAgentForwarding then "yes" else "no";
          KexAlgorithms = lib.mkIf cfg.pqcOnlyKex [
            "mlkem768x25519-sha256"
            "sntrup761x25519-sha512"
            "sntrup761x25519-sha512@openssh.com"
          ];
        };
      };

      networking.firewall.interfaces = lib.genAttrs cfg.allowedInterfaces (_: {
        allowedTCPPorts = cfg.ports;
      });
    };
}
