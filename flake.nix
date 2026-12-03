{
  description = "Coder configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    herdr.url = "github:herdrdev/herdr/master";
    herdr.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, flake-utils, herdr }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config = { allowUnfree = true; };
        };

        # Create oh-my-zsh nix configuration
        nixZshConfig = pkgs.writeText "nix.sh" ''
          source ~/.nix-profile/etc/profile.d/nix.sh
        '';

        # Create oh-my-zsh aliases for editor commands
        aliasesZshConfig = pkgs.writeText "aliases.zsh" ''
          alias vim="nvim"
          alias vi="nvim"
          alias less="bat"
          alias cat="bat"
        '';

        # Create herdr SSH login initialization
        herdrZshConfig = pkgs.writeText "herdr.zsh" ''
          if [[ -n "$SSH_CONNECTION" ]]; then
            if command -v herdr >/dev/null 2>&1; then
              herdr_started=0
              if ! herdr status server 2>/dev/null | grep -q '^status: running'; then
                setsid nohup herdr server </dev/null >/dev/null 2>&1 &
                herdr_started=1
                attempts=0
                until herdr status server 2>/dev/null | grep -q '^status: running' || [ "$attempts" -ge 20 ]; do
                  sleep 0.5
                  attempts=$((attempts + 1))
                done
              fi

              # Re-prompt cut-off turns only from the shell that started the server
              # (once per boot), not from every SSH shell.
              if [ "$herdr_started" -eq 1 ] && herdr status server 2>/dev/null | grep -q '^status: running'; then
                if [ -f "$HOME/.config/herdr/herdr-inflight.py" ]; then
                  setsid nohup python3 "$HOME/.config/herdr/herdr-inflight.py" resume </dev/null >/dev/null 2>&1 &
                fi
              fi
              unset herdr_started attempts

              # Attach this SSH login to herdr. Skip shells inside herdr panes (they
              # inherit SSH_CONNECTION), non-interactive or tty-less shells (scp,
              # rsync, ssh host cmd, agent tool shells) and VS Code terminals.
              # Detaching drops back to this shell.
              if [[ -o interactive && -t 0 && -t 1 && "$HERDR_ENV" != 1 && "$TERM_PROGRAM" != vscode ]]; then
                herdr
              fi
            fi
          fi
        '';



        # Setup script that creates/updates the oh-my-zsh config
        setupScript = pkgs.writeShellScriptBin "setup-nix-zsh" ''
          mkdir -p "$HOME/.oh-my-zsh/custom"

          update_managed_block() {
            local target="$1"
            local source="$2"
            local name="$3"
            local start="# >>> coder-dotfiles-managed:start >>>"
            local end="# <<< coder-dotfiles-managed:end <<<"
            local tmp
            tmp="$(mktemp)"

            if [ ! -f "$target" ]; then
              touch "$target"
            fi

            awk -v s="$start" -v e="$end" '
              $0 == s { in_block=1; next }
              $0 == e { in_block=0; next }
              !in_block { print }
            ' "$target" > "$tmp"

            {
              cat "$tmp"
              [ -s "$tmp" ] && [ "$(tail -c1 "$tmp" 2>/dev/null || true)" != "" ] && printf "\n"
              printf "%s\n" "$start"
              cat "$source"
              printf "%s\n" "$end"
            } > "$target"

            rm -f "$tmp"
            echo "Updated managed $name configuration"
          }

          update_managed_block "$HOME/.oh-my-zsh/custom/nix.sh" ${nixZshConfig} "Nix"
          update_managed_block "$HOME/.oh-my-zsh/custom/aliases.zsh" ${aliasesZshConfig} "aliases"
          update_managed_block "$HOME/.oh-my-zsh/custom/herdr.zsh" ${herdrZshConfig} "herdr"



          export PATH="$HOME/.local/bin:${pkgs.lib.makeBinPath [ herdr.packages.${system}.default pkgs.claude-code pkgs.python3 ]}:$PATH"

          if command -v herdr >/dev/null 2>&1; then
            if herdr integration status 2>/dev/null | grep -Eq '^claude: (not installed|outdated)'; then
              herdr integration install claude && echo "updated herdr claude integration" \
                || echo "warn: herdr claude integration install failed" >&2
            fi
          fi
        '';
        
      in
      {
        packages = {
          default = pkgs.buildEnv {
            name = "coder-tools";
            paths = with pkgs; [ 
              bat
              btop 
              claude-code
              codex
              delta
              emacs-nox
              herdr.packages.${system}.default
              neovim
              pgcli
              ripgrep 
            ];
          };
          setup-nix-zsh = setupScript;
        };
      });
}