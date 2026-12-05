# halix

NixOS flake for my machines. Every module under `modules/` is a `hal.<name>.enable`
option; hosts pick a profile (`profiles/desktop.nix` or `profiles/laptop.nix`) and
switch extra features on in `hosts/<name>/configuration.nix`.

## New machine

1. Install NixOS (UEFI) with the graphical or minimal installer and create your user.
2. Clone this repo to `~/Halix` (`nix-shell -p git` if git isn't installed yet).
3. Run `~/Halix/scripts/bootstrap.sh` and answer the prompts. It checks the
   machine, detects GPUs/battery, writes `hosts/<name>/`, builds and switches.
4. Reboot, then run `halix update` to commit the new host.

## Day to day

| Command | Alias | What it does |
|---|---|---|
| `halix update` | `update` | format → review diff → build (nh) → switch → commit |
| `halix upgrade` | `upgrade` | `nix flake update`, then the same; offers to revert flake.lock on failure |
| `halix clean` | `cleanup` | prune generations older than 30 days (keep ≥5), GC, refresh boot menu |

`-n/--dry-run` builds and shows the package diff without switching. A weekly
`nh clean` timer also runs in the background.
