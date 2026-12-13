{
  inputs,
  lib,
  pkgs,
  self,
}: let
  inherit (import ./lib.nix {inherit inputs lib pkgs;}) mkHomeTest loginScript nurAccommodation floorpAccommodation allowUnfree;
in
  mkHomeTest {
    name = "home-floorp";
    module = self.homeModules.floorp;
    modules = [
      nurAccommodation
      floorpAccommodation
      allowUnfree
    ];
    testScript =
      loginScript
      + ''
        machine.succeed("su - alice -c 'floorp --version'")
      '';
  }
