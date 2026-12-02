{ ctx }:
with ctx;
assert
  fishFeature.supportedEnvironments == [
    "nixos"
    "integrated-home"
    "standalone-home"
  ];
assert fishNixosEvaluation.config.programs.fish.enable;
assert fishHomeEvaluation.config.programs.fish.enable;
assert
  fishHomeEvaluation.config.programs.fish.shellAliases.nuq
  == "nix flake update qnix-modules --flake /home/check/Projects/qnix/client";
assert
  fishHomeEvaluation.config.programs.fish.shellAliases.nhs
  == "nh os switch /home/check/Projects/qnix/client";
assert fishHomeEvaluation.config.programs.fish.shellAliases.ga == "git add .";
assert builtins.elem pkgs.lsd fishHomeEvaluation.config.home.packages;
assert fishNixosEvaluation.config.qnix.persist.users."*".directories == [ ".local/share/fish" ];
assert
  shellPackagesFeature.supportedEnvironments == [
    "integrated-home"
    "standalone-home"
  ];
assert builtins.hasAttr "derivation" shellPackagesEvaluation.config.qnix.shell.packages.packages;
assert builtins.hasAttr "string" shellPackagesEvaluation.config.qnix.shell.packages.packages;
assert builtins.hasAttr "attrset" shellPackagesEvaluation.config.qnix.shell.packages.packages;
assert
  starshipFeature.supportedEnvironments == [
    "integrated-home"
    "standalone-home"
  ];
assert starshipEvaluation.config.programs.starship.enable;
assert starshipEvaluation.config.programs.starship.settings.add_newline == false;
assert starshipEvaluation.config.programs.starship.settings.format == "$directory$character";
assert
  zshFeature.supportedEnvironments == [
    "nixos"
    "integrated-home"
    "standalone-home"
  ];
assert zshNixosEvaluation.config.programs.zsh.enable;
assert zshNixosEvaluation.config.programs.zsh.autosuggestions.enable;
assert zshNixosEvaluation.config.programs.zsh.syntaxHighlighting.enable;
assert zshNixosEvaluation.config.programs.zsh.enableCompletion;
assert zshHomeEvaluation.config.programs.zsh.enable;
assert zshHomeEvaluation.config.programs.zsh.autosuggestion.enable;
assert zshNixosEvaluation.config.qnix.persist.users."*".files == [ ".zsh_history" ];
assert builtins.hasAttr "show-root-filesystem"
  impermanenceHomeEvaluation.config.qnix.shell.packages.packages;
assert
  gitFeature.supportedEnvironments == [
    "nixos"
    "integrated-home"
    "standalone-home"
  ];
assert
  gitNixosEvaluation.config.qnix.persist.users."*".directories == [
    ".config/git"
    ".config/gh"
  ];
assert gitHomeEvaluation.config.programs.git.enable;
assert gitHomeEvaluation.config.programs.git.lfs.enable;
assert gitHomeEvaluation.config.programs.git.signing.signByDefault;
assert gitHomeEvaluation.config.programs.git.signing.key == "0123456789ABCDEF";
assert gitHomeEvaluation.config.programs.git.settings.user.name == "QNix Check";
assert gitHomeEvaluation.config.programs.git.settings.user.email == "check@example.test";
assert gitHomeEvaluation.config.programs.git.settings.push.autoSetupRemote;
assert gitHomeEvaluation.config.programs.git.settings.alias.ci == "commit";
assert gitHomeEvaluation.config.programs.gh.enable;
assert gitHomeEvaluation.config.programs.gh.settings.git_protocol == "ssh";
assert pkgs.lib.hasInfix "Host github.com" gitHomeEvaluation.config.home.file.".ssh/config".text;
assert pkgs.lib.hasInfix "IdentityFile /run/secrets/github-ssh-key"
  gitHomeEvaluation.config.home.file.".ssh/config".text;
assert pkgs.lib.hasInfix "IdentitiesOnly yes" gitHomeEvaluation.config.home.file.".ssh/config".text;
assert gitSshSigningHomeEvaluation.config.programs.git.signing.format == "ssh";
assert gitSshSigningHomeEvaluation.config.programs.git.signing.signByDefault;
assert
  gitSshSigningHomeEvaluation.config.programs.git.signing.key
  == "key::ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestKey check@example.test";
assert pkgs.lib.hasSuffix "qnix-git-ssh-keygen"
  gitSshSigningHomeEvaluation.config.programs.git.signing.signer;
assert pkgs.lib.hasSuffix "git-allowed-signers"
  gitSshSigningHomeEvaluation.config.programs.git.settings.gpg.ssh.allowedSignersFile;
assert pkgs.lib.hasInfix "format = \"ssh\""
  gitSshSigningHomeEvaluation.config.xdg.configFile."git/config".text;
assert pkgs.lib.hasInfix "allowedSignersFile = "
  gitSshSigningHomeEvaluation.config.xdg.configFile."git/config".text;
assert
  gitSshIntegratedEvaluation.config.home-manager.users.check.programs.git.signing.format == "ssh";
assert
  gitSshIntegratedEvaluation.config.home-manager.users.check.programs.git.signing.key
  == "key::ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestKey check@example.test";
assert pkgs.lib.hasSuffix "git-allowed-signers"
  gitSshIntegratedEvaluation.config.home-manager.users.check.programs.git.settings.gpg.ssh.allowedSignersFile;
assert
  direnvFeature.supportedEnvironments == [
    "nixos"
    "integrated-home"
    "standalone-home"
  ];
assert direnvNixosEvaluation.config.qnix.persist.users."*".directories == [ ".local/share/direnv" ];
assert direnvHomeEvaluation.config.programs.direnv.enable;
assert direnvHomeEvaluation.config.programs.direnv.enableFishIntegration;
assert direnvHomeEvaluation.config.programs.direnv.enableZshIntegration;
assert direnvHomeEvaluation.config.programs.direnv.nix-direnv.enable;
pkgs.runCommand "qnix-shell-check" { } "touch $out"
