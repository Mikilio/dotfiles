{
  lib,
  config,
  options,
  ...
}: let
  cfg = config.dotfiles.networking;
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
          settings = {
            wifi-security.psk-flags = "1";
          };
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
