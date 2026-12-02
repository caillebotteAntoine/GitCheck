#!/usr/bin/env bash
# install.sh — Install git-check into ~/.local/bin (no sudo, no download).
# Run it from the cloned repository. Safe to run again (idempotent).
#
# Kept compatible with bash 3.2 so it can report a too-old bash on macOS.
set -euo pipefail

src_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
src="$src_dir/bin/git-check"
bin_dir="$HOME/.local/bin"
dest="$bin_dir/git-check"

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

# --- Source -----------------------------------------------------------------
[[ -f $src ]] || die "$src not found. Run install.sh from the cloned git-check repository."

# --- Dependencies -----------------------------------------------------------
missing=()
for cmd in bash git find xargs timeout realpath; do
  command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
if (( ${#missing[@]} )); then
  die "missing required command(s): ${missing[*]}"
fi

# git-check runs with the first `bash` found in PATH (#!/usr/bin/env bash).
bash_major=$(bash -c 'echo "${BASH_VERSINFO[0]}"')
if (( bash_major < 4 )); then
  die "bash >= 4 is required, found $(bash -c 'echo "$BASH_VERSION"') at $(command -v bash).
       On macOS: brew install bash"
fi

# GNU options used by git-check.
find . -maxdepth 0 -printf '' >/dev/null 2>&1 \
  || die "'find' does not support -printf (GNU findutils required; on macOS: brew install findutils)."
realpath -e . >/dev/null 2>&1 \
  || die "'realpath' does not support -e (GNU coreutils required; on macOS: brew install coreutils)."

# --- Install ----------------------------------------------------------------
mkdir -p -- "$bin_dir"
if [[ -f $dest ]] && cmp -s -- "$src" "$dest"; then
  printf 'git-check is already up to date in %s\n' "$dest"
else
  action=Installed; [[ -e $dest ]] && action=Updated
  cp -- "$src" "$dest"
  printf '%s git-check in %s\n' "$action" "$dest"
fi
chmod 755 -- "$dest"

# --- PATH check -------------------------------------------------------------
case ":${PATH:-}:" in
  *":$bin_dir:"*) ;;
  *)
    case ${SHELL:-} in
      */zsh) rc=.zshrc ;;
      *)     rc=.bashrc ;;
    esac
    printf '\nWarning: %s is not in your PATH.\n' "$bin_dir"
    printf 'Add this line to ~/%s, then open a new terminal:\n\n' "$rc"
    # shellcheck disable=SC2016  # the line must be printed literally
    printf '    export PATH="$HOME/.local/bin:$PATH"\n'
    ;;
esac

printf '\nDone. Try: git-check ~/projects   (or: git check)\n'
