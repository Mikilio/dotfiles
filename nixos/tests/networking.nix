{
  inputs,
  lib,
  pkgs,
  self,
}: let
  inherit (import ./lib.nix {inherit inputs lib pkgs;}) mkTest;
in
  mkTest {
    name = "networking";
    module = self.nixosModules.networking;
    modules = [
      {
        dotfiles.networking.target = "desktop";
      }
      ({config, ...}: {
        assertions = [
          {
            assertion = config.networking.networkmanager.enable;
            message = "NetworkManager should be enabled";
          }
          {
            assertion = config.networking.networkmanager.dispatcherScripts != [];
            message = "the wifi secret dispatcher should be enabled";
          }
          {
            assertion = config.services.resolved.enable;
            message = "systemd-resolved should be enabled";
          }
          {
            assertion = config.services.openssh.enable;
            message = "openssh should be enabled";
          }
          {
            assertion = config.networking.nftables.enable;
            message = "nftables should be enabled";
          }
        ];
      })
    ];
    testScript = ''
      machine.wait_for_unit("multi-user.target")
      machine.wait_for_unit("NetworkManager.service")
      machine.wait_for_unit("systemd-resolved.service")

      with subtest("wifi passwords move to the secret manager by default"):
          # A new wifi profile stores its password in plain text in the
          # profile file.
          machine.succeed(
              "nmcli connection add type wifi con-name dotfiles-wifi-test ifname '*' autoconnect no ssid dotfiles-wifi-test"
              " 802-11-wireless-security.key-mgmt wpa-psk 802-11-wireless-security.psk test-password-123"
          )
          machine.succeed('test "$(nmcli -g 802-11-wireless-security.psk-flags connection show dotfiles-wifi-test)" = 0')
          machine.succeed("grep -q '^psk=' /etc/NetworkManager/system-connections/dotfiles-wifi-test.nmconnection")

          # The pre-up dispatcher makes the secret agent-owned and drops the
          # plain-text copy from the profile.
          machine.succeed(
              "CONNECTION_UUID=$(nmcli -g connection.uuid connection show dotfiles-wifi-test)"
              " NM_DISPATCHER_ACTION=pre-up /etc/NetworkManager/dispatcher.d/pre-up.d/03userscript0001"
          )
          machine.succeed('test "$(nmcli -g 802-11-wireless-security.psk-flags connection show dotfiles-wifi-test)" = 1')
          machine.succeed("! nmcli -s -g 802-11-wireless-security.psk connection show dotfiles-wifi-test | grep -q .")
          machine.succeed("! grep -q '^psk=' /etc/NetworkManager/system-connections/dotfiles-wifi-test.nmconnection")

          machine.succeed("nmcli connection delete dotfiles-wifi-test")
    '';
  }
