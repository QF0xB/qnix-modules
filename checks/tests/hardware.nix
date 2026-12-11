{ ctx }:
with ctx;
assert bluetoothFeature.supportedEnvironments == [ "nixos" ];
assert bluetoothEvaluation.config.hardware.bluetooth.enable;
assert !bluetoothEvaluation.config.hardware.bluetooth.powerOnBoot;
assert bluetoothEvaluation.config.hardware.bluetooth.settings.General.Experimental;
assert bluetoothEvaluation.config.services.blueman.enable;
assert !laptopBluetoothEvaluation.config.hardware.bluetooth.powerOnBoot;
assert laptopFeature.supportedEnvironments == [ "nixos" ];
assert laptopEvaluation.config.services.libinput.enable;
assert !laptopEvaluation.config.services.libinput.touchpad.tapping;
assert !laptopEvaluation.config.services.libinput.touchpad.naturalScrolling;
assert laptopEvaluation.config.services.logind.settings.Login.HandleLidSwitch == "hibernate";
assert
  laptopEvaluation.config.services.logind.settings.Login.HandleLidSwitchExternalPower == "lock";
assert laptopEvaluation.config.services.logind.settings.Login.HandleLidSwitchDocked == "ignore";
assert laptopEvaluation.config.services.logind.settings.Login.HandlePowerKey == "suspend";
assert nvidiaFeature.supportedEnvironments == [ "nixos" ];
assert nvidiaEvaluation.config.hardware.graphics.enable;
assert nvidiaEvaluation.config.hardware.graphics.enable32Bit;
assert nvidiaEvaluation.config.services.xserver.videoDrivers == [ "nvidia" ];
assert nvidiaEvaluation.config.hardware.nvidia.modesetting.enable;
assert nvidiaEvaluation.config.hardware.nvidia.open;
assert nvidiaEvaluation.config.hardware.nvidia.nvidiaSettings;
assert !nvidiaEvaluation.config.hardware.nvidia.powerManagement.enable;
assert
  nvidiaEvaluation.config.hardware.nvidia.package
  == nvidiaEvaluation.config.boot.kernelPackages.nvidiaPackages.stable;
assert !(builtins.elem "nvidia_drm" nvidiaEvaluation.config.boot.initrd.kernelModules);
assert builtins.all
  (mod: builtins.elem mod nvidiaEarlyKmsEvaluation.config.boot.initrd.kernelModules)
  [
    "nvidia"
    "nvidia_modeset"
    "nvidia_uvm"
    "nvidia_drm"
  ];
assert powerManagementFeature.supportedEnvironments == [ "nixos" ];
assert powerManagementEvaluation.config.services.upower.enable;
assert powerManagementEvaluation.config.services.power-profiles-daemon.enable;
assert powerManagementEvaluation.config.powerManagement.cpuFreqGovernor == "schedutil";
assert thunderboltFeature.supportedEnvironments == [ "nixos" ];
assert thunderboltEvaluation.config.services.hardware.bolt.enable;
assert thunderboltEvaluation.config.services.hardware.bolt.package == pkgs.bolt;
pkgs.runCommand "qnix-hardware-check" { } "touch $out"
