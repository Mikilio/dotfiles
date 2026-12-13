{
  lib,
  config,
  options,
  pkgs,
  ...
}: let
  cfg = config.dotfiles.networking;

  # NetworkManager has no global default for secret flags and no dispatcher
  # event for connection creation, so a systemd path unit watches the profile
  # directory instead: wifi profiles that appear there store their password
  # in plain text, so new ones are made agent-owned (the secret agent, e.g.
  # nm-applet with the Secret Service, then saves the password in the secret
  # manager) and drop their plain-text copy. Profiles that already existed
  # when this first ran are only marked as known and left untouched.
  wifiSecretsAgentOwned = pkgs.writeShellScript "wifi-secrets-agent-owned" ''
    profiles=/etc/NetworkManager/system-connections
    state=/var/lib/network-manager-wifi-secrets
    nmcli=/run/current-system/sw/bin/nmcli

    shopt -s nullglob
    files=("$profiles"/*)

    # First run: treat everything that already exists as known so only
    # connections created from now on are converted.
    if [ ! -d "$state" ]; then
      mkdir -p "$state"
      for f in "''${files[@]}"; do
        uuid=$(sed -n -E 's/^uuid=(.+)$/\1/p' "$f" | head -n1)
        [ -n "$uuid" ] && : > "$state/$uuid"
      done
      exit 0
    fi

    # The state directory can disappear again while the script is not
    # running; markers must stay writable either way.
    mkdir -p "$state"

    for f in "''${files[@]}"; do
      uuid=$(sed -n -E 's/^uuid=(.+)$/\1/p' "$f" | head -n1)
      [ -n "$uuid" ] || continue
      [ -e "$state/$uuid" ] && continue

      # Only wifi profiles with a stored plain-text password qualify.
      grep -q '^\[wifi-security\]' "$f" && grep -q '^psk=' "$f" || continue

      flags=$(sed -n -E 's/^psk-flags=([0-9]+)$/\1/p' "$f" | head -n1)
      if [ "''${flags:-0}" != "0" ]; then
        : > "$state/$uuid"
        continue
      fi

      # Make the secret agent-owned so the password is saved by the secret
      # manager (the Secret Service, e.g. rosec via nm-applet) and drop the
      # plain-text copy from the profile.
      if
        $nmcli connection modify "$uuid" 802-11-wireless-security.psk-flags 1 &&
          $nmcli connection modify "$uuid" 802-11-wireless-security.psk ""
      then
        : > "$state/$uuid"
      fi
    done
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
          # path-triggered service above is what enforces agent-owned
          # secrets.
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

      systemd = {
        # Watches for new connection profiles and runs the conversion
        # service whenever the profile directory changes.
        paths.network-manager-wifi-secrets = {
          description = "Watch for new NetworkManager connections";
          wantedBy = ["multi-user.target"];
          pathConfig.PathChanged = ["/etc/NetworkManager/system-connections"];
        };
        services.network-manager-wifi-secrets = {
          description = "Store wifi passwords of new connections in the secret manager";
          after = ["NetworkManager.service"];
          wantedBy = ["multi-user.target"];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = "${wifiSecretsAgentOwned}";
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
            "/var/lib/network-manager-wifi-secrets"
          ];
          files = ["/var/lib/NetworkManager/seen-bssids"];
        };
      };
    });
}
