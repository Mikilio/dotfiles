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
            assertion = builtins.hasAttr "network-manager-wifi-secrets" config.systemd.paths;
            message = "the wifi secret path unit should be enabled";
          }
          {
            assertion = builtins.hasAttr "network-manager-wifi-secrets" config.systemd.services;
            message = "the wifi secret service should be enabled";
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

      with subtest("new wifi connections store their password in the secret manager"):
          # The boot run of the service marked the (empty) set of existing
          # connections as known, so this profile counts as new.
          machine.succeed("test -d /var/lib/network-manager-wifi-secrets")
          machine.succeed(
              "nmcli connection add type wifi con-name dotfiles-wifi-test ifname '*' autoconnect no ssid dotfiles-wifi-test"
              " 802-11-wireless-security.key-mgmt wpa-psk 802-11-wireless-security.psk test-password-123"
          )
          machine.succeed('test "$(nmcli -g 802-11-wireless-security.psk-flags connection show dotfiles-wifi-test)" = 0')
          machine.succeed("grep -q '^psk=' /etc/NetworkManager/system-connections/dotfiles-wifi-test.nmconnection")

          # The .path unit picks the new profile up on its own.
          machine.wait_until_succeeds(
              'test "$(nmcli -g 802-11-wireless-security.psk-flags connection show dotfiles-wifi-test)" = 1'
          )
          machine.succeed("! nmcli -s -g 802-11-wireless-security.psk connection show dotfiles-wifi-test | grep -q .")
          machine.succeed("! grep -q '^psk=' /etc/NetworkManager/system-connections/dotfiles-wifi-test.nmconnection")

          machine.succeed("nmcli connection delete dotfiles-wifi-test")

      with subtest("connections that already existed are left alone"):
          # Stop the path unit so creating the profile below cannot
          # schedule a conversion run before the state is reset.
          machine.succeed("systemctl stop network-manager-wifi-secrets.path")
          machine.wait_until_succeeds("! systemctl is-active network-manager-wifi-secrets.service")
          machine.succeed(
              "nmcli connection add type wifi con-name dotfiles-wifi-old ifname '*' autoconnect no ssid dotfiles-wifi-old"
              " 802-11-wireless-security.key-mgmt wpa-psk 802-11-wireless-security.psk old-password-123"
          )
          # A first run without the state directory treats every existing
          # profile as known, so the password stays where it is.
          machine.succeed("rm -rf /var/lib/network-manager-wifi-secrets")
          machine.succeed("systemctl start network-manager-wifi-secrets.service")
          machine.succeed("systemctl start network-manager-wifi-secrets.service")
          machine.succeed('test "$(nmcli -g 802-11-wireless-security.psk-flags connection show dotfiles-wifi-old)" = 0')
          machine.succeed("grep -q '^psk=' /etc/NetworkManager/system-connections/dotfiles-wifi-old.nmconnection")

          machine.succeed("nmcli connection delete dotfiles-wifi-old")
          machine.succeed("systemctl start network-manager-wifi-secrets.path")
    '';
  }
