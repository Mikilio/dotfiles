{
  inputs,
  lib,
  pkgs,
  self,
}: let
  inherit (import ./lib.nix {inherit inputs lib pkgs;}) mkHomeTest loginScript;
in
  mkHomeTest {
    name = "home-ai";
    module = self.homeModules.ai;
    # The module's `programs.herdr.plugins` references `pkgs.herdr-nvim`,
    # which the repo overlay provides. The overlay module also pulls in NUR.
    #
    # `ai` now imports the local herdr module, which derives the slice ceiling
    # from the facter report; give the VM the same report the real machine has.
    modules = [
      self.nixosModules.overlays
      ({...}: {
        hardware.facter.reportPath = ../../fixtures/facter.json;
        hardware.facter.enable = lib.mkForce false;
      })
    ];
    testScript =
      loginScript
      + ''
        machine.succeed("su - alice -c 'test -f ~/.config/herdr/config.toml'")
        machine.succeed("su - alice -c 'grep -q auto_switch ~/.config/herdr/config.toml'")
        machine.succeed("su - alice -c 'herdr plugin list --json | grep -q chmarax.herdr-nvim'")
        machine.succeed("su - alice -c 'herdr --version'")

        # herdr's own status view is the source of truth: every agent this
        # module enables should report its hook as installed and current.
        # herdr locates the claude integration via CLAUDE_CONFIG_DIR.
        with subtest("herdr agent integrations are installed"):
            status = machine.succeed(
                "su - alice -c 'CLAUDE_CONFIG_DIR=$HOME/.config/claude herdr integration status'"
            )
            for target in ("pi", "claude", "opencode"):
                assert f"{target}: current" in status, f"{target} not current:\n{status}"
      '';
  }
