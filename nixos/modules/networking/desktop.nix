{
  lib,
  config,
  options,
  pkgs,
  ...
}: let
  cfg = config.dotfiles.networking;

  # NetworkManager has no global default for secret flags: without this,
  # wifi passwords are stored in plain text in the connection profile
  # (/etc/NetworkManager/system-connections). Making the secret
  # agent-owned on every pre-up moves it to the secret manager (the
  # Secret Service, e.g. rosec via nm-applet) instead: the profile drops
  # its plain-text copy and the agent is asked for the password on the
  # next activation, which saves it there.
  wifiSecretsAgentOwned = pkgs.writeShellScript "wifi-secrets-agent-owned" ''
    [ "''${NM_DISPATCHER_ACTION:-}" = "pre-up" ] || exit 0

    con="''${CONNECTION_UUID:-}"
    [ -n "$con" ] || exit 0

    nmcli=/run/current-system/sw/bin/nmcli

    type="$($nmcli --get-values connection.type connection show "$con" 2>/dev/null)" || exit 0
    [ "$type" = "802-11-wireless" ] || exit 0

    flags="$($nmcli --get-values 802-11-wireless-security.psk-flags connection show "$con" 2>/dev/null)" || exit 0
    psk="$($nmcli --show-secrets --get-values 802-11-wireless-security.psk connection show "$con" 2>/dev/null)" || psk=""
    [ "$flags" = "0" ] && [ -n "$psk" ] || exit 0

    $nmcli connection modify "$con" 802-11-wireless-security.psk-flags 1 &&
      $nmcli connection modify "$con" 802-11-wireless-security.psk ""
  '';
in {
  config = lib.mkIf (cfg.target == "desktop") ({
      # client networking configuration
      networking = {
        firewall = {
          # if packets are still dropped, they will show up in dmesg
          logReversePathDrops = true;
        };

        nameservers = [
          "45.90.28.0#193dfc.dns.nextdns.io"
          "2a07:a8c0::#193dfc.dns.nextdns.io"
          "45.90.30.0#193dfc.dns.nextdns.io"
          "2a07:a8c1::#193dfc.dns.nextdns.io"
        ];

        networkmanager = {
          enable = true;
          dns = "systemd-resolved";
          # Note: a `wifi-security.psk-flags` default here is not a
          # supported NetworkManager.conf key (NM ignores it); the
          # dispatcher script above is what enforces agent-owned secrets.
          dispatcherScripts = [
            {
              type = "pre-up";
              source = wifiSecretsAgentOwned;
            }
          ];
        };

        # to setup networks and infrastructure shenanigans
        nftables.enable = true;
      };

      hardware.facter.detected.dhcp.enable = false;

      services = {
        #Allow ssh from self
        openssh = {
          enable = true;
          openFirewall = false;
        };
        # DNS resolver
        resolved = {
          enable = true;
          settings.Resolve = {
            # "true" is strict DoT: DNS to a server without DoT support fails.
            # Opportunistic keeps DoT where supported and falls back to plain DNS
            # on networks that don't support it.
            DNSOverTLS = "opportunistic";
            DNSSEC = "allow-downgrade";
          };
        };
      };
    }
    // lib.optionalAttrs (options.environment?persistence)
    {
      environment.persistence = {
        "/persistent/storage" = {
          directories = [
            {
              directory = "/etc/NetworkManager/system-connections";
              mode = "0700";
            }
          ];
        };
        "/persistent/cache" = {
          directories = [
            "/var/lib/nftables"
            "/var/lib/NetworkManager"
          ];
          files = ["/var/lib/NetworkManager/seen-bssids"];
        };
      };
    });
}
