# Coder Dot Files

## Coder Startup

Coder runs [install.sh](install.sh) on each workspace boot. It installs Nix and
the tool profile when needed, then always runs `nix run .#setup-nix-zsh` to
refresh shell configuration, update Herdr's Claude integration, and start the
Herdr server if it is not already running. Linux `setsid` and `nohup` must be
available. Claude conversations resume when a Herdr client attaches. If present,
`~/.config/herdr/herdr-inflight.py` is also run with `resume` by the SSH shell that
starts the server, so once per boot; it only re-prompts turns cut off by the reboot.
An interactive SSH login then attaches to Herdr (starting the server first if needed);
shells inside Herdr panes, non-interactive SSH commands and VS Code terminals do not.

## Codespaces + Determinate Nix

This repo uses the Determinate Systems installer in [install-nix.sh](.devcontainer/scripts/install-nix.sh) for Codespaces bootstrap:

```bash
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix \
  | sh -s -- install linux --init none --determinate --no-confirm
```

Codespaces runs this automatically from [devcontainer.json](.devcontainer/devcontainer.json) via `postCreateCommand`.

## NixOS status

The [NixOS status page](https://status.nixos.org/) shows the current operational status of NixOS infrastructure, including build farm health, cache availability, and service incidents. It is useful when troubleshooting flakes, package availability, or wider Nix ecosystem outages.

## Update flake.lock

This repo updates automatically every 7 days, on Sunday at 00:00 UTC. To trigger an update manually, go to **Actions** > **Update flake.lock** > **Run workflow**.

```bash
nix flake update # Update all inputs
nix flake lock --update-input nixpkgs # Update only nixpkgs
```
