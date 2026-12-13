{
  pkgs,
  lib,
  config,
  options,
  ...
}: {
  imports = [
    # `programs.herdr.plugins` is provided by the local herdr module; upstream
    # home-manager only ships the base herdr options.
    ../herdr.nix
  ];

  config = {
    programs = let
      context = ''
        You are running on NixOS. Key facts:

        - You have access to all nix CLI commands.
        - If a tool or package is missing, install it impermanently with `nix-shell -p <package> --run "..."` or `nix run nixpkgs#<package> -- ...`. Do not attempt to use package managers like apt, dnf, or brew.
        - If a command fails because a binary is missing, reach for nix first.

        All dependencies you care about are likely in the nix store. Always use the nix CLI to discover them.
        DO NOT search or query the nix store with any unix commands.

        ## Nix resource bounds

        Keep every nix invocation tight — a bounded job set, never the whole machine.

        - Pass `--max-jobs` and `--cores` to anything that fans out (`nix build`, `nix build .#...`, `nix flake check`); wrap the heaviest ones in `systemd-run --user --scope -p CPUQuota=… -p MemoryMax=…`.
        - Verify a flake one output at a time: `nix eval .#checks.<system>.<name> --apply 'drv: drv.drvPath'` names the check that broke, where `nix flake check` evaluates every output and reports only the first failure. Reserve `nix flake check` for when the user asks for a whole-flake run, and cap it (`--no-build --max-jobs 1 --cores 1`) even then.
        - A cached evaluation is not a verification. Re-run with `--option eval-cache false` when the claim is "this evaluates", not "this is unchanged" — the cache answers both, and only one of them is the finding.

        ## Engineering skills

        Matt Pocock's full suite of stable skills is installed verbatim from upstream (engineering + productivity). User-invoked skills are fired by typing `/name` (e.g. `/grill-with-docs`); model-invoked skills (`/tdd`, `/code-review`, `/codebase-design`, `/domain-modeling`, `/diagnosing-bugs`, `/research`, `/prototype`, `/wizard`, `/grilling`) fire automatically when the task fits. `/ask-matt` is the router over the user-invoked skills.

        The flow:

        - `/grill-me` or `/grill-with-docs` — interview to sharpen a plan or design. `/grill-with-docs` also builds the project's shared language, writing `CONTEXT.md` and ADRs lazily via `/domain-modeling`.
        - `/wayfinder <effort>` — for work too big for one session: chart a decision-ticket map on the repo's issue tracker and resolve one ticket per session until the way is clear.
        - `/to-spec #<map>` — collapse the conversation or map into a single spec issue (Problem Statement / Solution / User Stories / Implementation Decisions incl. seams / Testing Decisions / Out of Scope / Further Notes). No interview — pure synthesis.
        - `/to-tickets` — break the spec into tracer-bullet tickets with blocking edges, each sized to one fresh context window, published to the tracker.
        - `/implement` — drive `/tdd` at the pre-agreed seams, run `/code-review`, then commit.
        - `/triage` moves incoming issues through triage roles; `/handoff` bridges sessions; `/wait-what` re-pitches anything that doesn't land.

        Run `/setup-matt-pocock-skills` once per repo to configure the issue tracker (GitHub, Linear, or local files), triage labels, and docs location. `CONTEXT.md` is the shared vocabulary — keep it sharp via `/domain-modeling`.

        Note: OpenSpec's `/opsx:*` commands are also available via the `openspec` CLI where a repo has been initialized with it — an independent, alternative flow kept around for comparison.
      '';
      skills = {
        ask-matt = ./skills/ask-matt;
        codebase-design = ./skills/codebase-design;
        code-review = ./skills/code-review;
        diagnosing-bugs = ./skills/diagnosing-bugs;
        domain-modeling = ./skills/domain-modeling;
        grilling = ./skills/grilling;
        grill-me = ./skills/grill-me;
        grill-with-docs = ./skills/grill-with-docs;
        handoff = ./skills/handoff;
        implement = ./skills/implement;
        improve-codebase-architecture = ./skills/improve-codebase-architecture;
        prototype = ./skills/prototype;
        research = ./skills/research;
        resolving-merge-conflicts = ./skills/resolving-merge-conflicts;
        setup-matt-pocock-skills = ./skills/setup-matt-pocock-skills;
        tdd = ./skills/tdd;
        teach = ./skills/teach;
        to-questionnaire = ./skills/to-questionnaire;
        to-spec = ./skills/to-spec;
        to-tickets = ./skills/to-tickets;
        triage = ./skills/triage;
        wait-what = ./skills/wait-what;
        wayfinder = ./skills/wayfinder;
        wizard = ./skills/wizard;
        writing-for-agents = ./skills/writing-for-agents;
      };
    in {
      claude-code = {
        enable = true;
        enableMcpIntegration = true;
        configDir = "${config.xdg.configHome}/claude";
        inherit context skills;
        settings.hooks.SessionStart = [
          {
            matcher = "*";
            hooks = [
              {
                type = "command";
                command = "$HOME/.config/claude/hooks/herdr-agent-state.sh";
                timeout = 10;
              }
            ];
          }
        ];
      };

      opencode = {
        enable = true;
        enableMcpIntegration = true;
        inherit context skills;
      };

      herdr = {
        enable = true;
        plugins."chmarax.herdr-nvim" = {
          package = pkgs.herdr-nvim;
        };
        settings = {
          onboarding = false;

          theme = {
            name = "terminal";
            auto_switch = true;
            dark_name = "terminal";
            light_name = "terminal";
          };

          keys = {
            prefix = "ctrl+space";
            previous_tab = "alt+p";
            next_tab = "alt+n";
            copy_mode = "prefix+v";
            focus_pane_left = "ctrl+left";
            focus_pane_down = "ctrl+down";
            focus_pane_up = "ctrl+up";
            focus_pane_right = "ctrl+right";
            split_vertical = "prefix+%";
            split_horizontal = ''prefix+"'';
            command = [
              {
                key = "prefix+e";
                type = "plugin_action";
                command = "chmarax.herdr-nvim.toggle";
                description = "toggle nvim sidebar";
              }
              {
                key = "prefix+o";
                type = "plugin_action";
                command = "chmarax.herdr-nvim.pick-file";
                description = "open file from agent output";
              }
            ];
          };

          worktrees = {
            directory = "~/Code/worktrees";
          };

          ui = {
            prompt_new_tab_name = false;
            agent_panel_sort = "priority";
            show_agent_labels_on_pane_borders = true;
            toast = {
              delivery = "system";
            };
          };
        };
      };

      mcp = {
        enable = true;
        servers = {
          playwright = {
            enabled = false;
            command = "docker";
            args = ["run" "-i" "--rm" "--init" "--pull=always" "mcr.microsoft.com/playwright/mcp"];
          };
        };
      };
    };

    home =
      {
        # herdr's hook scripts ship inside the binary, not the store path,
        # so they can only be installed imperatively — refresh on every
        # activation.
        activation.herdrIntegrations = lib.mkIf config.programs.herdr.enable (
          lib.hm.dag.entryAfter ["writeBoundary"] (
            let
              herdrExe = lib.getExe pkgs.herdr;
              claudeDir = config.home.sessionVariables.CLAUDE_CONFIG_DIR;
            in ''
              export CLAUDE_CONFIG_DIR="${claudeDir}"
              # herdr >= 0.8 refuses to install an integration unless the
              # target app's directory already exists.
              mkdir -p "$HOME/.pi/agent/extensions" "$CLAUDE_CONFIG_DIR" "$HOME/.config/opencode"
              for target in pi claude opencode; do
                if ! ${herdrExe} integration install "$target"; then
                  echo "herdrIntegrations: warning: $target integration install failed" >&2
                fi
              done
            ''
          )
        );
        packages = with pkgs; [
          mgrep
          openspec
          nono
          pi-coding-agent
        ];
      }
      // lib.optionalAttrs (builtins.hasAttr "persistence" options.home)
      {
        persistence."/persistent/cache" = {
          directories = [
            {
              directory = ".local/share/opencode";
              mode = "0700";
            }
            {
              directory = ".config/herdr";
              mode = "0700";
            }
            {
              directory = ".config/claude/hooks";
              mode = "0755";
            }
            {
              directory = ".config/opencode/plugins";
              mode = "0755";
            }
            {
              directory = ".pi/agent/extensions";
              mode = "0755";
            }
          ];
        };

        persistence."/persistent/storage" = {
          directories = [
            {
              directory = ".local/state/herdr";
              mode = "0700";
            }
          ];
        };
      };
  };
}
