#!/usr/bin/env bats
# Tests for bin/git-check, install.sh and uninstall.sh.
# Each test runs in its own temporary directory with a temporary HOME.

setup() {
  ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  SCRIPT="$ROOT/bin/git-check"

  export HOME="$BATS_TEST_TMPDIR/home"
  export GIT_CONFIG_NOSYSTEM=1
  mkdir -p "$HOME"
  git config --global user.name  "Test User"
  git config --global user.email "test@example.com"
  git config --global init.defaultBranch main
  git config --global advice.detachedHead false

  # Scanned directory (with a space, to exercise quoting everywhere).
  WORK="$BATS_TEST_TMPDIR/work dir"
  mkdir -p "$WORK"

  # Bare remote with one commit on main, created outside the scanned directory.
  REMOTE="$BATS_TEST_TMPDIR/remote.git"
  git init -q --bare "$REMOTE"
  git clone -q "$REMOTE" "$BATS_TEST_TMPDIR/seed" 2>/dev/null
  echo hello > "$BATS_TEST_TMPDIR/seed/README"
  git -C "$BATS_TEST_TMPDIR/seed" add README
  git -C "$BATS_TEST_TMPDIR/seed" commit -q -m "initial"
  git -C "$BATS_TEST_TMPDIR/seed" push -q -u origin main
}

# clone NAME — clone the remote into the scanned directory
clone() { git clone -q "$REMOTE" "$WORK/$1"; }

# commit_in DIR — create an empty commit in DIR
commit_in() { git -C "$1" commit -q --allow-empty -m "change in $1"; }

# --- Repository states -------------------------------------------------------

@test "clean repo: reported as up to date, exit 0" {
  clone repo
  run "$SCRIPT" "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"✅ repo"* ]]
  [[ $output == *"✅ All 1 repo(s) up to date"* ]]
}

@test "uncommitted changes are reported, exit 1" {
  clone repo
  echo change >> "$WORK/repo/README"
  touch "$WORK/repo/untracked"
  run "$SCRIPT" "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"⚠️ 2 uncommitted change(s)"* ]]
  [[ $output == *"❗ 1/1 repo(s) need attention"* ]]
}

@test "ahead: commits to push are reported" {
  clone repo
  commit_in "$WORK/repo"
  commit_in "$WORK/repo"
  run "$SCRIPT" "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"⬆️ main: 2 to push"* ]]
}

@test "behind: commits to pull are reported after fetch" {
  clone repo
  commit_in "$BATS_TEST_TMPDIR/seed"
  git -C "$BATS_TEST_TMPDIR/seed" push -q
  run "$SCRIPT" "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"🔁 Fetching 1 repo(s)..."* ]]
  [[ $output == *"⬇️ main: 1 to pull"* ]]
}

@test "diverged branch: one line with both counts" {
  clone repo
  commit_in "$WORK/repo"
  commit_in "$BATS_TEST_TMPDIR/seed"
  commit_in "$BATS_TEST_TMPDIR/seed"
  git -C "$BATS_TEST_TMPDIR/seed" push -q
  run "$SCRIPT" "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"↕️ main: diverged, 1 to push, 2 to pull"* ]]
  [[ $output != *"⬆️"* ]]
  [[ $output != *"⬇️"* ]]
}

@test "-n: does not fetch, so remote changes are not seen" {
  clone repo
  commit_in "$BATS_TEST_TMPDIR/seed"
  git -C "$BATS_TEST_TMPDIR/seed" push -q
  run "$SCRIPT" -n "$WORK"
  [ "$status" -eq 0 ]
  [[ $output != *"Fetching"* ]]
  [[ $output == *"✅ repo"* ]]
}

@test "branch without upstream is reported" {
  clone repo
  git -C "$WORK/repo" checkout -q -b feature
  run "$SCRIPT" -n "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"🚫 feature: no upstream"* ]]
}

@test "deleted upstream branch is reported" {
  clone repo
  git -C "$WORK/repo" checkout -q -b feature
  git -C "$WORK/repo" push -q -u origin feature 2>/dev/null
  git -C "$WORK/repo" checkout -q main
  git -C "$REMOTE" branch -q -D feature
  run "$SCRIPT" "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"🗑️ feature: upstream deleted"* ]]
}

@test "stash entries are reported" {
  clone repo
  echo change >> "$WORK/repo/README"
  git -C "$WORK/repo" stash -q
  run "$SCRIPT" -n "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"📦 1 stash(es)"* ]]
  [[ $output != *"uncommitted"* ]]
}

@test "detached HEAD is reported" {
  clone repo
  git -C "$WORK/repo" checkout -q --detach
  run "$SCRIPT" -n "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"📍 detached HEAD"* ]]
}

@test "fetch failure is reported" {
  clone repo
  git -C "$WORK/repo" remote set-url origin "$BATS_TEST_TMPDIR/missing.git"
  run "$SCRIPT" "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"❌ fetch failed"* ]]
}

@test "paths with spaces are handled" {
  mkdir -p "$WORK/my projects"
  clone "my projects/repo one"
  clone "my projects/repo two"
  commit_in "$WORK/my projects/repo two"
  run "$SCRIPT" "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"✅ my projects/repo one"* ]]
  [[ $output == *"my projects/repo two"*"main: 1 to push"* ]]
  [[ $output == *"1/2 repo(s) need attention"* ]]
}

@test "the scanned directory itself can be a repo" {
  clone repo
  run "$SCRIPT" -n "$WORK/repo"
  [ "$status" -eq 0 ]
  [[ $output == *"✅ ."* ]]
}

# --- Options and exit codes --------------------------------------------------

@test "-q: only repos with issues are shown" {
  clone clean
  clone dirty
  touch "$WORK/dirty/new-file"
  run "$SCRIPT" -q "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"dirty"* ]]
  [[ $output != *"clean"* ]]
}

@test "-q: exit 0 and only the summary when everything is clean" {
  clone repo
  run "$SCRIPT" -q -n "$WORK"
  [ "$status" -eq 0 ]
  [[ $output != *"✅ repo"* ]]
  [[ $output == *"✅ All 1 repo(s) up to date"* ]]
}

@test "-j: parallel fetch with a custom job count" {
  clone a
  clone b
  clone c
  run "$SCRIPT" -j 2 "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"All 3 repo(s) up to date"* ]]
}

@test "defaults to the current directory" {
  clone repo
  cd "$WORK" || return 1
  run "$SCRIPT" -n
  [ "$status" -eq 0 ]
  [[ $output == *"✅ repo"* ]]
}

@test "no repositories found: exit 0" {
  run "$SCRIPT" "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"No git repositories found"* ]]
}

@test "nonexistent directory: exit 2" {
  run "$SCRIPT" "$BATS_TEST_TMPDIR/does-not-exist"
  [ "$status" -eq 2 ]
  [[ $output == *"No such directory"* ]]
}

@test "invalid option: exit 2" {
  run "$SCRIPT" -x
  [ "$status" -eq 2 ]
  [[ $output == *"Invalid option: -x"* ]]
}

@test "-h: prints usage, exit 0" {
  run "$SCRIPT" -h
  [ "$status" -eq 0 ]
  [[ $output == *"Usage: git-check"* ]]
  [[ $output == *"Exit code"* ]]
}

# --- --pull -------------------------------------------------------------------

# push_upstream N — push N new commits to the remote from the seed clone
push_upstream() {
  for _ in $(seq "$1"); do commit_in "$BATS_TEST_TMPDIR/seed"; done
  git -C "$BATS_TEST_TMPDIR/seed" push -q
}

@test "--pull: lists then fast-forwards a clean repo before the report, exit 0" {
  clone repo
  push_upstream 2
  run "$SCRIPT" --pull "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"⬇️ 1 repo(s) to pull:"*"repo (main, 2 commit(s))"*"✅ repo: pulled"*"✅ repo"*"✅ All 1 repo(s) up to date"* ]]
  [[ $output != *"main: 2 to pull"* ]]
  [ "$(git -C "$WORK/repo" rev-parse HEAD)" = "$(git -C "$REMOTE" rev-parse main)" ]
}

@test "-p: short form of --pull" {
  clone repo
  push_upstream 1
  run "$SCRIPT" -p "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"✅ repo: pulled"* ]]
}

@test "--pull: skips a repo with uncommitted changes" {
  clone repo
  push_upstream 1
  echo change >> "$WORK/repo/README"
  before=$(git -C "$WORK/repo" rev-parse HEAD)
  run "$SCRIPT" --pull "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"⬇️ Nothing to pull"* ]]
  [ "$(git -C "$WORK/repo" rev-parse HEAD)" = "$before" ]
}

@test "--pull: skips a repo with commits to push on any branch" {
  clone diverged
  clone other
  commit_in "$WORK/diverged"
  git -C "$WORK/other" checkout -q -b feature
  git -C "$WORK/other" push -q -u origin feature 2>/dev/null
  commit_in "$WORK/other"
  git -C "$WORK/other" checkout -q main
  push_upstream 1
  run "$SCRIPT" --pull "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"⬇️ Nothing to pull"* ]]
  [ "$(git -C "$WORK/other" rev-parse main)" != "$(git -C "$REMOTE" rev-parse main)" ]
}

@test "--pull: a pulled repo with other issues still needs attention" {
  clone repo
  push_upstream 1
  git -C "$WORK/repo" checkout -q -b feature
  git -C "$WORK/repo" checkout -q main
  run "$SCRIPT" --pull "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"✅ repo: pulled"* ]]
  [[ $output == *"🚫 feature: no upstream"* ]]
}

@test "--pull: a failed pull is reported, exit 1" {
  clone repo
  push_upstream 1
  touch "$WORK/repo/.git/index.lock"
  run "$SCRIPT" --pull "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"❌ repo: pull failed"* ]]
  [[ $output == *"⬇️ main: 1 to pull"* ]]
  [[ $output == *"❌ pull failed"* ]]
}

@test "--pull: nothing to pull when everything is up to date" {
  clone repo
  run "$SCRIPT" --pull "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"⬇️ Nothing to pull"* ]]
}

# --- --push -------------------------------------------------------------------

@test "--push: lists then pushes a repo that is ahead before the report, exit 0" {
  clone repo
  commit_in "$WORK/repo"
  commit_in "$WORK/repo"
  run "$SCRIPT" --push "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"⬆️ 1 repo(s) to push:"*"repo (main: 2 commit(s))"*"✅ repo: pushed"*"✅ repo"*"✅ All 1 repo(s) up to date"* ]]
  [[ $output != *"main: 2 to push"* ]]
  [ "$(git -C "$WORK/repo" rev-parse HEAD)" = "$(git -C "$REMOTE" rev-parse main)" ]
}

@test "-P: short form of --push" {
  clone repo
  commit_in "$WORK/repo"
  run "$SCRIPT" -P "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"✅ repo: pushed"* ]]
}

@test "--push: pushes every branch that is ahead, not only the current one" {
  clone repo
  git -C "$WORK/repo" checkout -q -b feature
  git -C "$WORK/repo" push -q -u origin feature 2>/dev/null
  commit_in "$WORK/repo"
  git -C "$WORK/repo" checkout -q main
  commit_in "$WORK/repo"
  run "$SCRIPT" --push "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"repo (feature: 1 commit(s), main: 1 commit(s))"* ]]
  [ "$(git -C "$WORK/repo" rev-parse feature)" = "$(git -C "$REMOTE" rev-parse feature)" ]
  [ "$(git -C "$WORK/repo" rev-parse main)" = "$(git -C "$REMOTE" rev-parse main)" ]
}

@test "--push: pushes to the upstream branch even when its name differs" {
  clone repo
  git -C "$WORK/repo" checkout -q -b local-name
  git -C "$WORK/repo" push -q -u origin local-name:remote-name 2>/dev/null
  commit_in "$WORK/repo"
  run "$SCRIPT" --push "$WORK"
  [ "$status" -eq 0 ]
  [ "$(git -C "$WORK/repo" rev-parse local-name)" = "$(git -C "$REMOTE" rev-parse remote-name)" ]
  [ -z "$(git -C "$REMOTE" rev-parse -q --verify refs/heads/local-name)" ]
}

@test "--push: skips a diverged branch (never forces)" {
  clone repo
  commit_in "$WORK/repo"
  push_upstream 1
  remote_before=$(git -C "$REMOTE" rev-parse main)
  run "$SCRIPT" --push "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"⬆️ Nothing to push"* ]]
  [[ $output == *"↕️ main: diverged, 1 to push, 1 to pull"* ]]
  [ "$(git -C "$REMOTE" rev-parse main)" = "$remote_before" ]
}

@test "--push: skips branches with no upstream or a deleted upstream" {
  clone repo
  git -C "$WORK/repo" checkout -q -b local
  commit_in "$WORK/repo"
  git -C "$WORK/repo" checkout -q -b gone
  git -C "$WORK/repo" push -q -u origin gone 2>/dev/null
  git -C "$REMOTE" branch -q -D gone
  commit_in "$WORK/repo"
  run "$SCRIPT" --push "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"⬆️ Nothing to push"* ]]
  [ -z "$(git -C "$REMOTE" rev-parse -q --verify refs/heads/local)" ]
  [ -z "$(git -C "$REMOTE" rev-parse -q --verify refs/heads/gone)" ]
}

@test "--push: pushes a repo even with uncommitted changes" {
  clone repo
  commit_in "$WORK/repo"
  echo change >> "$WORK/repo/README"
  run "$SCRIPT" --push "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"✅ repo: pushed"* ]]
  [[ $output == *"⚠️ 1 uncommitted change(s)"* ]]
  [ "$(git -C "$WORK/repo" rev-parse HEAD)" = "$(git -C "$REMOTE" rev-parse main)" ]
}

@test "--push: a failed push is reported, exit 1" {
  clone repo
  commit_in "$WORK/repo"
  printf '#!/bin/sh\nexit 1\n' > "$REMOTE/hooks/pre-receive"
  chmod +x "$REMOTE/hooks/pre-receive"
  run "$SCRIPT" --push "$WORK"
  [ "$status" -eq 1 ]
  [[ $output == *"❌ repo: push failed"* ]]
  [[ $output == *"⬆️ main: 1 to push"* ]]
  [[ $output == *"❌ push failed"* ]]
}

@test "--push: nothing to push when everything is up to date" {
  clone repo
  run "$SCRIPT" --push "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"⬆️ Nothing to push"* ]]
}

@test "--pull --push: pulls the repos behind and pushes the repos ahead" {
  clone ahead
  clone behind
  commit_in "$WORK/ahead"
  git -C "$WORK/ahead" push -q
  commit_in "$WORK/ahead"
  run "$SCRIPT" --pull --push "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"✅ behind: pulled"*"✅ ahead: pushed"* ]]
  [[ $output == *"✅ All 2 repo(s) up to date"* ]]
}

@test "invalid long option: exit 2" {
  run "$SCRIPT" --nope
  [ "$status" -eq 2 ]
  [[ $output == *"Invalid option: --nope"* ]]
}

# --- install.sh / uninstall.sh ---------------------------------------------

@test "install.sh: installs an executable copy into ~/.local/bin" {
  run env PATH="$HOME/.local/bin:$PATH" "$ROOT/install.sh"
  [ "$status" -eq 0 ]
  [ -x "$HOME/.local/bin/git-check" ]
  cmp -s "$SCRIPT" "$HOME/.local/bin/git-check"
  [[ $output == *"Installed git-check"* ]]
  [[ $output == *"Try: git-check"* ]]
  [[ $output != *"not in your PATH"* ]]
}

@test "install.sh: is idempotent" {
  "$ROOT/install.sh" >/dev/null
  run "$ROOT/install.sh"
  [ "$status" -eq 0 ]
  [[ $output == *"already up to date"* ]]
  [ -x "$HOME/.local/bin/git-check" ]
}

@test "install.sh: updates an outdated copy" {
  mkdir -p "$HOME/.local/bin"
  echo outdated > "$HOME/.local/bin/git-check"
  run "$ROOT/install.sh"
  [ "$status" -eq 0 ]
  [[ $output == *"Updated git-check"* ]]
  cmp -s "$SCRIPT" "$HOME/.local/bin/git-check"
}

@test "install.sh: prints the PATH line when ~/.local/bin is missing from PATH" {
  run env PATH=/usr/bin:/bin SHELL=/bin/bash "$ROOT/install.sh"
  [ "$status" -eq 0 ]
  [[ $output == *"not in your PATH"* ]]
  [[ $output == *"~/.bashrc"* ]]
  # shellcheck disable=SC2016  # literal line expected in the output
  [[ $output == *'export PATH="$HOME/.local/bin:$PATH"'* ]]
  [ ! -e "$HOME/.bashrc" ]
  [ ! -e "$HOME/.zshrc" ]
}

@test "install.sh: suggests ~/.zshrc for zsh users" {
  run env PATH=/usr/bin:/bin SHELL=/bin/zsh "$ROOT/install.sh"
  [ "$status" -eq 0 ]
  [[ $output == *"~/.zshrc"* ]]
  [ ! -e "$HOME/.zshrc" ]
}

@test "install.sh: stops with a clear message when a dependency is missing" {
  fake="$BATS_TEST_TMPDIR/fakebin"
  mkdir -p "$fake"
  for cmd in bash find xargs timeout realpath dirname mkdir cmp cp chmod; do
    ln -s "$(command -v "$cmd")" "$fake/$cmd"
  done
  run env PATH="$fake" "$fake/bash" "$ROOT/install.sh"
  [ "$status" -eq 1 ]
  [[ $output == *"missing required command(s): git"* ]]
  [ ! -e "$HOME/.local/bin/git-check" ]
}

@test "installed copy runs" {
  "$ROOT/install.sh" >/dev/null
  clone repo
  run "$HOME/.local/bin/git-check" -n "$WORK"
  [ "$status" -eq 0 ]
  [[ $output == *"✅ repo"* ]]
}

@test "uninstall.sh: removes the installed script" {
  "$ROOT/install.sh" >/dev/null
  run "$ROOT/uninstall.sh"
  [ "$status" -eq 0 ]
  [[ $output == *"Removed $HOME/.local/bin/git-check"* ]]
  [ ! -e "$HOME/.local/bin/git-check" ]
}

@test "uninstall.sh: is safe when nothing is installed" {
  run "$ROOT/uninstall.sh"
  [ "$status" -eq 0 ]
  [[ $output == *"Nothing to do"* ]]
}

@test "repos inside Python virtual environments are skipped" {
  clone repo
  for venv in .venv venv .tox .nox; do
    mkdir -p "$WORK/repo/$venv/src"
    git init -q "$WORK/repo/$venv/src/dep"
  done
  printf '.venv/\nvenv/\n.tox/\n.nox/\n' > "$WORK/repo/.git/info/exclude"
  run "$SCRIPT" -n "$WORK"
  [ "$status" -eq 0 ]
  [[ $output != *"src/dep"* ]]
  [[ $output == *"✅ All 1 repo(s) up to date"* ]]
}
