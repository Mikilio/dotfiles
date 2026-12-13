{
  inputs,
  lib,
  pkgs,
  ...
}: let
  stable = import inputs.nixpkgs-stable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };
  patched = import inputs.patched {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };

  noGPU = import inputs.nixpkgs {
    inherit (pkgs.stdenv.hostPlatform) system;
    config = {
      rocmSupport = lib.mkForce false;
      cudaSupport = lib.mkForce false;
    };
  };
in {
  nixpkgs = {
    config = {
      permittedInsecurePackages = [
        #user spoofing
        "jitsi-meet-1.0.8792"
        #for zotero
        "firefox-esr-140-bin-unwrapped-140.17.0esr"
        #EOL but used
        "electron-40.10.5"
      ];
      allowUnfreePredicate = pkg:
        builtins.elem [] (
          map (re: builtins.match re (lib.getName pkg)) [
            # The Wall of Shame
            "steam.*"
            "languagetool*"
            "tampermonkey*"
            "wikiwand.*"
            "discord.*"
            "teams"
            "slack.*"
            "zoom.*"
            "easyroam-connect-desktop"
            "wappalyzer"
            "obsidian"
            "teamviewer.*"
            "claude-code"
            "libfprint-2-tod1-goodix"
            "firefox-esr-140-bin-unwrapped"
          ]
        );
      allowUnsupportedSystem = true;
    };

    overlays = [
      inputs.sops-nix.overlays.default
      inputs.nur.overlays.default
      #all normal overrides
      (final: prev: {
        lib =
          prev.lib
          // {
            mkOptional =
              # Name for the created option
              name:
                prev.lib.mkOption {
                  default = true;
                  example = true;
                  description = "Whether to enable ${name}.";
                  type = lib.types.bool;
                };
          };

        inherit (stable) davfs2;
        # Floorp was removed from nixpkgs unstable on 2026-11-27; keep using
        # the stable binary until the module is migrated to another browser.
        inherit (stable) floorp-bin floorp-bin-unwrapped;

        discord = prev.discord-canary.override {
          nss = prev.nss_latest;
          withOpenASAR = true;
          withVencord = true;
        };

        vivaldi = prev.vivaldi.override {
          proprietaryCodecs = true;
          enableWidevine = true;
        };

        fjordlauncher = let
          inherit (pkgs.stdenv.hostPlatform) system;
        in
          inputs.fjordlauncher.packages.${system}.fjordlauncher.override {
            fjordlauncher-unwrapped =
              inputs.fjordlauncher.packages.${system}.fjordlauncher-unwrapped.overrideAttrs
              (o: {
                patches =
                  (o.patches or [])
                  ++ [
                    ./fjord/no_drm.patch
                    ./fjord/no_zip_mime.patch
                  ];
              });
          };

        python3 = prev.python3.override {
          packageOverrides = python-self: python-super: {
            pypass = python-super.pypass.overrideAttrs (o: {
              patches =
                (o.patches or [])
                ++ [
                  ./pypass/multi-gpgid.patch
                ];
            });
            beets = prev.python3.pkgs.beets;
            beets-xtractor = with prev.python3.pkgs;
              buildPythonPackage rec {
                pname = "beets-xtractor";
                version = "v0.4.2";
                pyproject = true;

                src = pkgs.fetchFromGitHub {
                  owner = "adamjakab";
                  repo = "BeetsPluginXtractor";
                  rev = version;
                  hash = "sha256-it4qQ2OS4qBEaGLJK8FVGpjlvg0MQICazV7TAM8lH9s=";
                };

                build-system = [
                  setuptools
                ];

                nativeBuildInputs = [
                  beets-minimal
                ];
              };
          };
        };

        herdr-nvim = let
          src = pkgs.fetchFromGitHub {
            owner = "ChmaraX";
            repo = "herdr-nvim";
            rev = "9ce76bba554ba022ee622bcf7b04793011728aa2";
            hash = "sha256-szXayf81beA0ti9kx0uQja49+G59Og2bYOze8v+pbik=";
          };
        in
          pkgs.rustPlatform.buildRustPackage {
            pname = "herdr-nvim";
            version = "0.1.1";
            inherit src;
            cargoLock.lockFile = "${src}/Cargo.lock";
            postInstall = ''
              cp -r $src/lua $out/lua
              cp $src/herdr-plugin.toml $out/
              mkdir -p $out/herdr
              cp $src/herdr/run.sh $out/herdr/
              chmod +x $out/herdr/run.sh
            '';
          };

        zen-browser = inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default;

        # Zoom, again.
        # https://qumulo.zoom.us
        zoom-us = prev.zoom-us.overrideAttrs {
          version = "6.2.10.4983";
          src = pkgs.fetchurl {
            url = "https://zoom.us/client/6.2.10.4983/zoom_x86_64.pkg.tar.xz";
            hash = "sha256-lPUKxkXI3yB/fCY05kQSJhTGSsU6v+t8nq5H6FLwhrk=";
          };
        };
      })
    ];
  };
}
