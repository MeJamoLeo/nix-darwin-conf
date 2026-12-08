# Agent instructions

New modules: see [modules/CLAUDE.md](./modules/CLAUDE.md). Before committing, run `nix flake check`.

## Comments

This section overrides any broader comment rule, including a user-level one.

- How: names and structure (`let` bindings, extracted modules).
- What: tests (flake `checks`, `assertions`).
- Why: commit messages.
- Our own why-not: an `assertions` entry or a flake check if it can be enforced, otherwise only the
  commit message.

The only comments allowed:

1. Non-obvious behavior forced by something external we cannot change (macOS, a nixpkgs or upstream
   bug, a vendor, Homebrew). 1-2 lines, with the upstream issue or docs link if one exists.
2. `mkOption` `description`.
3. License headers, and suppressions of style-only formatter or lint rules.

Never: history, dates, "verified by measuring", investigation logs, narration, commented-out code.
If unsure whether a comment is allowed, delete it.
