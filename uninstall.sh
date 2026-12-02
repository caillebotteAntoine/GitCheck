#!/usr/bin/env bash
# uninstall.sh — Remove git-check from ~/.local/bin. Safe to run again.
set -euo pipefail

dest="$HOME/.local/bin/git-check"

if [[ -e $dest || -L $dest ]]; then
  rm -f -- "$dest"
  printf 'Removed %s\n' "$dest"
else
  printf 'Nothing to do: %s is not installed\n' "$dest"
fi
