# Agent guidelines for Halix

NixOS flake for the user's machines (`halix` desktop, `halix-laptop`). These notes apply to
any AI agent working in this repo.

## Validate only — never rebuild unless asked

- After editing Nix files, only syntax-check them: `nix-instantiate --parse <file>`.
- Do NOT run any of these unless the user explicitly asks in that session:
  `nixos-rebuild`, `nh os switch/build`, `nix build`, `nix flake update`, `nix flake lock`,
  full-system `nix eval`, or the `halix update` / `halix upgrade` / `halix clean` scripts.
- The user runs builds and switches themselves. When done, tell them what to run
  (e.g. `halix update`, or `halix upgrade` if a new flake input needs locking).
- Don't commit; `halix update` commits as `Build: gen N (host)` / `Upgrade: gen N (host)`.

## Layout

- `modules/` — every module is a `hal.<name>.enable` option (`core`, `desktop`, `hardware`,
  `programs`, `services`); new modules must be imported in `modules/default.nix`.
- `profiles/` — role bundles (`desktop.nix`, `laptop.nix`) that enable sets of modules.
- `hosts/<name>/` — per-machine config; `hosts/template` is used by `scripts/bootstrap.sh`.
- `scripts/halix.sh` — the `halix` command (update / upgrade / clean).
