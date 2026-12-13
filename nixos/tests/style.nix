{
  inputs,
  lib,
  pkgs,
  self,
}: let
  inherit (import ./lib.nix {inherit inputs lib pkgs;}) mkTest;
in
  mkTest {
    name = "style";
    module = self.nixosModules.style;
    modules = [
      ({
        config,
        options,
        ...
      }: {
        assertions = [
          {
            assertion = lib.any (lib.hasInfix "nixosModules.style is deprecated") config.warnings;
            message = "style module should emit a deprecation warning";
          }
          {
            assertion = !(options ? stylix);
            message = "deprecated style module must not import Stylix";
          }
        ];
      })
    ];
    testScript = ''
      machine.wait_for_unit("multi-user.target")
    '';
  }
