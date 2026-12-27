# devenv builds its Nix 2.35 fork with nixComponents_git, which has moved on
# to 2.37 and no longer compiles it. Same change as nixpkgs 8ce2e12339
# ("devenv: fix build"); drop this once nixos-unstable includes it.
{ devenv, nixVersions }:

devenv.override {
  nixVersions = nixVersions // {
    nixComponents_git = nixVersions.nixComponents_2_35;
  };
}
