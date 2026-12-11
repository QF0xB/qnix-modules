{ ctx }:
with ctx;
let
  loginEvaluation = mkNixos (
    persistFeature.optionModules
    ++ gnomeKeyringFeature.optionModules
    ++ gnomeKeyringFeature.nixosModules
    ++ yubikeyFeature.optionModules
    ++ yubikeyFeature.nixosModules
    ++ [
      {
        qnix.security.yubikey = {
          login = true;
          sudo = true;
          polkit = true;
          u2f.mappings.check = [ "key-handle,public-key,es256,+presence" ];
        };
      }
    ]
  );
  pam = loginEvaluation.config.security.pam.services;
in
assert builtins.all
  (
    name:
    let
      auth = pam.${name}.rules.auth;
    in
    auth.unix.enable
    && auth.unix.control == "sufficient"
    && auth.u2f.enable
    && auth.u2f.control == "sufficient"
    && auth.unix.order < auth.u2f.order
    && auth.u2f.order < auth.deny.order
    && auth.deny.enable
    && auth.deny.control == "required"
  )
  [
    "login"
    "sddm"
  ];
assert builtins.all
  (
    name:
    let
      auth = pam.${name}.rules.auth;
    in
    auth.unix.enable
    && auth.unix.control == "sufficient"
    && auth.u2f.enable
    && auth.u2f.control == "sufficient"
    && auth.u2f.order < auth.unix.order
    && (!(auth ? unix-early) || auth.u2f.order < auth.unix-early.order)
    && auth.u2f.order < auth.deny.order
    && auth.deny.enable
    && auth.deny.control == "required"
  )
  [
    "sudo"
    "polkit-1"
  ];
assert pam.login.rules.auth.unix-early.order < pam.login.rules.auth.gnome_keyring.order;
assert pam.login.rules.auth.gnome_keyring.order < pam.login.rules.auth.unix.order;
assert pam.login.rules.auth.unix.order < pam.login.rules.auth.u2f.order;
assert
  gpgFeature.supportedEnvironments == [
    "nixos"
    "integrated-home"
    "standalone-home"
  ];
assert gpgNixosEvaluation.config.programs.gnupg.agent.enable;
assert !gpgNixosEvaluation.config.programs.gnupg.agent.enableSSHSupport;
assert gpgNixosEvaluation.config.qnix.persist.users."*".directories == [ ".gnupg" ];
assert gpgHomeEvaluation.config.programs.gpg.enable;
assert gpgHomeEvaluation.config.services.gpg-agent.enable;
assert !gpgHomeEvaluation.config.services.gpg-agent.enableSshSupport;
assert gpgHomeEvaluation.config.programs.gpg.settings.use-agent;
assert builtins.length gpgHomeEvaluation.config.programs.gpg.publicKeys == 1;
assert
  (builtins.elemAt gpgHomeEvaluation.config.programs.gpg.publicKeys 0).text == "test-public-key";
assert (builtins.elemAt gpgHomeEvaluation.config.programs.gpg.publicKeys 0).trust == 4;
assert gnomeKeyringFeature.supportedEnvironments == [ "nixos" ];
assert gnomeKeyringEvaluation.config.services.gnome.gnome-keyring.enable;
assert gnomeKeyringEvaluation.config.security.pam.services.login.enableGnomeKeyring;
assert gnomeKeyringEvaluation.config.security.pam.services.sddm.enableGnomeKeyring;
assert
  gnomeKeyringEvaluation.config.qnix.persist.users."*".directories == [ ".local/share/keyrings" ];
assert !(builtins.elem pkgs.seahorse gnomeKeyringEvaluation.config.environment.systemPackages);
assert builtins.elem pkgs.seahorse gnomeKeyringGuiEvaluation.config.environment.systemPackages;
assert polkitFeature.supportedEnvironments == [ "nixos" ];
assert polkitEvaluation.config.security.polkit.enable;
assert polkitEvaluation.config.qnix.security.polkit.allowUserPowerCommands;
assert
  builtins.match ".*org.freedesktop.login1.reboot.*" polkitEvaluation.config.security.polkit.extraConfig
  != null;
assert !polkitDisabledEvaluation.config.qnix.security.polkit.allowUserPowerCommands;
assert
  builtins.match ".*org.freedesktop.login1.reboot.*" polkitDisabledEvaluation.config.security.polkit.extraConfig
  == null;
assert sopsFeature.supportedEnvironments == [ "nixos" ];
assert secretsProfileEvaluation.config.qnix.security.sops.validateSopsFiles == false;
assert secretsProfileEvaluation.config.sops.validateSopsFiles == false;
assert sopsEvaluation.config.sops.defaultSopsFile == /dev/null;
assert !sopsEvaluation.config.sops.validateSopsFiles;
assert sopsEvaluation.config.sops.age.generateKey;
assert sopsEvaluation.config.sops.age.keyFile == "/var/lib/sops/age/keys.txt";
assert sopsEvaluation.config.sops.secrets.example.key == "example";
assert sopsEvaluation.config.sops.secrets.example.path == "/run/secrets/example";
assert sopsEvaluation.config.sops.secrets.example.owner == "check";
assert sopsEvaluation.config.sops.secrets.example.group == "users";
assert sopsEvaluation.config.sops.secrets.example.mode == "0440";
assert sopsEvaluation.config.sops.secrets.example.neededForUsers;
assert sopsEvaluation.config.sops.secrets.example.restartUnits == [ "example.service" ];
assert yubikeyFeature.supportedEnvironments == [ "nixos" ];
assert yubikeyEvaluation.config.services.pcscd.enable;
assert yubikeyEvaluation.config.hardware.gpgSmartcards.enable;
assert !yubikeyEvaluation.config.security.pam.u2f.enable;
assert builtins.elem pkgs.pam_u2f yubikeyEvaluation.config.environment.systemPackages;
assert builtins.all (name: !yubikeyEvaluation.config.security.pam.services.${name}.u2f.enable) [
  "su"
  "other"
];
assert yubikeyEvaluation.config.security.pam.u2f.settings.cue == false;
assert yubikeyEvaluation.config.security.pam.u2f.settings.origin == "pam://check";
assert yubikeyEvaluation.config.security.pam.services.login.u2f.enable;
assert yubikeyEvaluation.config.security.pam.services.sudo.u2f.enable;
assert yubikeyEvaluation.config.qnix.security.yubikey.gui;
assert yubikeyEvaluation.config.qnix.security.yubikey.touchDetector;
assert builtins.elem pkgs.yubioath-flutter yubikeyEvaluation.config.environment.systemPackages;
assert builtins.elem pkgs.yubikey-touch-detector yubikeyEvaluation.config.environment.systemPackages;
assert yubikeyEvaluation.config.systemd.user.services.yubikey-touch-detector.wantedBy
  == [ "graphical-session.target" ];
assert builtins.elem pkgs.gnupg
  yubikeyEvaluation.config.systemd.user.services.yubikey-touch-detector.path;
assert yubikeyEvaluation.config.systemd.user.services.yubikey-touch-detector.serviceConfig.ExecStart
  == "${pkgs.yubikey-touch-detector}/bin/yubikey-touch-detector --notify";
assert builtins.elem "usbip-core" yubikeyUsbipExportEvaluation.config.boot.kernelModules;
assert builtins.elem "usbip-host" yubikeyUsbipExportEvaluation.config.boot.kernelModules;
assert yubikeyUsbipExportEvaluation.config.networking.firewall.interfaces.wt0.allowedTCPPorts == [ 3240 ];
assert builtins.hasAttr "qnix-yubikey-usbip-export" yubikeyUsbipExportEvaluation.config.systemd.services;
assert builtins.elem "qnix-yubikey-share" (
  map (package: package.pname or package.name) yubikeyUsbipExportEvaluation.config.environment.systemPackages
);
assert builtins.match ".*qnix-yubikey-usbip-export\\.service.*" yubikeyUsbipExportEvaluation.config.security.polkit.extraConfig != null;
assert builtins.elem "usbip-core" yubikeyUsbipImportEvaluation.config.boot.kernelModules;
assert builtins.elem "vhci-hcd" yubikeyUsbipImportEvaluation.config.boot.kernelModules;
assert builtins.hasAttr "qnix-yubikey-usbip-import" yubikeyUsbipImportEvaluation.config.systemd.services;
assert yubikeyUsbipImportEvaluation.config.systemd.services.qnix-yubikey-usbip-import.wantedBy == [ "multi-user.target" ];
assert opensshFeature.supportedEnvironments == [ "nixos" ];
assert opensshEvaluation.config.services.openssh.enable;
assert !opensshEvaluation.config.services.openssh.openFirewall;
assert opensshEvaluation.config.services.openssh.settings.PermitRootLogin == "no";
assert opensshEvaluation.config.services.openssh.settings.PasswordAuthentication == false;
assert opensshEvaluation.config.services.openssh.settings.AllowAgentForwarding == "no";
assert opensshEvaluation.config.networking.firewall.interfaces.wt0.allowedTCPPorts == [ 22 ];
assert
  (builtins.head opensshEvaluation.config.services.openssh.hostKeys).path
  == "/persist/etc/ssh/ssh_host_mldsa44_ed25519_key";
assert (builtins.head opensshEvaluation.config.services.openssh.hostKeys).type == "mldsa44-ed25519";
assert
  opensshEvaluation.config.services.openssh.settings.KexAlgorithms == [
    "mlkem768x25519-sha256"
    "sntrup761x25519-sha512"
    "sntrup761x25519-sha512@openssh.com"
  ];
pkgs.runCommand "qnix-security-check"
  {
    usbipImportUnit = yubikeyUsbipImportEvaluation.config.systemd.services.qnix-yubikey-usbip-import.serviceConfig.ExecStart;
    usbipExportStart = yubikeyUsbipExportEvaluation.config.systemd.services.qnix-yubikey-usbip-export.serviceConfig.ExecStartPre;
    usbipExportStop = yubikeyUsbipExportEvaluation.config.systemd.services.qnix-yubikey-usbip-export.serviceConfig.ExecStopPost;
  }
  ''
    test -x "$usbipImportUnit"
    test -x "$usbipExportStart"
    test -x "$usbipExportStop"
    touch $out
  ''
