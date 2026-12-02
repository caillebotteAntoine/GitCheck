# git-check

[![CI](https://github.com/caillebotteAntoine/GitCheck/actions/workflows/ci.yml/badge.svg)](https://github.com/caillebotteAntoine/GitCheck/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Find every git repository under a directory and show which ones are out of sync.

```console
$ git-check ~/projects
🔁 Fetching 6 repo(s)...
api
  ⚠️ 2 uncommitted change(s)
  🚫 feature/login: no upstream
  ⬆️ main: 2 to push
✅ blog
docs
  ⬇️ main: 3 to pull
dotfiles
  📦 1 stash(es)
scripts
  📍 detached HEAD
webapp
  ↕️ main: diverged, 1 to push, 1 to pull
  🗑️ old-fix: upstream deleted

❗ 5/6 repo(s) need attention
```

## Features

- Finds every git repository under a directory, at any depth (Python virtual
  environments such as `.venv`, `venv`, `.tox` and `.nox` are skipped).
- Fetches all repositories in parallel (`git fetch --all --prune`, 30 s timeout each).
- Checks **every local branch**, not just the current one.
- Reports each problem with an emoji:

  | Emoji | Meaning |
  |-------|---------|
  | ✅ | Repository is clean and up to date |
  | ⚠️ | Uncommitted changes (staged, unstaged or untracked files) |
  | ⬆️ | Commits to push |
  | ⬇️ | Commits to pull |
  | ↕️ | Branch has diverged: commits to push **and** to pull |
  | 🚫 | Branch has no upstream |
  | 🗑️ | Upstream branch was deleted on the remote |
  | 📦 | Stash entries |
  | 📍 | Detached HEAD |
  | ❌ | Fetch failed |
- Quiet mode to show only the repositories that need attention.
- Clear exit codes, so it works in scripts and cron jobs.
- Handles paths with spaces. Colors are used only when the output is a terminal.
- A single bash script with no dependencies beyond standard tools.

## Requirements

- **bash ≥ 4**
- **git**
- **GNU coreutils** (`realpath`, `timeout`, `sort`, `mktemp`)
- **GNU findutils** (`find`, `xargs`)

These are already installed on any modern Linux distribution. On macOS, see
[Troubleshooting](#bash-is-too-old-on-macos).

## Installation

```sh
git clone https://github.com/caillebotteAntoine/GitCheck.git
cd GitCheck
./install.sh        # or: make install
```

`install.sh` copies `bin/git-check` to `~/.local/bin/git-check`. It needs no `sudo` and
downloads nothing. It checks the dependencies first, and you can run it again at any time,
for example after a `git pull`, to update your copy.

### If `~/.local/bin` is not in your PATH

The installer tells you when `~/.local/bin` is not in your `PATH`. It never edits your
shell configuration itself. Add this line to `~/.bashrc` (bash) or `~/.zshrc` (zsh):

```sh
export PATH="$HOME/.local/bin:$PATH"
```

Then open a new terminal, or run `source ~/.bashrc` (or `source ~/.zshrc`), and check:

```sh
command -v git-check    # should print ~/.local/bin/git-check
```

## Usage

```text
git-check [-n] [-q] [-j JOBS] [DIR]
```

`DIR` defaults to the current directory.

| Option    | Description                                     |
|-----------|-------------------------------------------------|
| `-n`      | No fetch: offline and faster, but uses the remote state from the last fetch |
| `-q`      | Quiet: show only the repositories with issues   |
| `-j JOBS` | Number of parallel fetches (default: 8)         |
| `-h`      | Show help                                       |

### Examples

```sh
git-check                   # check repositories under the current directory
git-check ~/projects        # check repositories under ~/projects
git-check -q ~/projects     # show only the repositories that need attention
git-check -n ~/projects     # skip fetching (offline)
git-check -j 16 ~/projects  # use 16 parallel fetches
```

### Exit codes

| Code | Meaning                                          |
|------|--------------------------------------------------|
| `0`  | All repositories are clean and up to date (or no repository was found) |
| `1`  | At least one repository needs attention          |
| `2`  | Usage error (invalid option, directory not found) |

So you can use it in a script:

```sh
git-check -q ~/projects || echo "Some repositories need attention"
```

## Use as a git subcommand

Git runs any executable named `git-<name>` in your `PATH` as `git <name>`. Once
installed, this works without any extra setup:

```sh
git check ~/projects
git check -q
```

## Troubleshooting

### `git-check: command not found`

`~/.local/bin` is not in your `PATH`. See
[If `~/.local/bin` is not in your PATH](#if-localbin-is-not-in-your-path), then open a
new terminal.

### `❌ fetch failed`

git-check fetches without prompting: it sets `GIT_TERMINAL_PROMPT=0` and runs SSH with
`BatchMode=yes`, so a fetch that needs a password or a passphrase fails instead of
hanging. Common causes:

- **SSH key with a passphrase that is not loaded.** Start an agent and add your key:
  `eval "$(ssh-agent)" && ssh-add`.
- **Unknown host key.** Connect once by hand to accept it: `ssh -T git@github.com`.
- **HTTPS remote without a credential helper.** Configure one
  (`git config --global credential.helper cache`) or switch the remote to SSH.
- **Network issue or deleted remote.** Run `git -C <repo> fetch --all` to see the
  real error message.
- **Slow remote.** Each fetch has a 30 s timeout.

Use `-n` to skip fetching completely.

### bash is too old on macOS

macOS ships bash 3.2, and git-check needs bash ≥ 4 (it uses `mapfile`). macOS also lacks
the GNU options of `find` and `realpath`. Install them with [Homebrew](https://brew.sh):

```sh
brew install bash coreutils findutils
```

Then put the GNU tools first in your `PATH` (adjust `/opt/homebrew` to `/usr/local` on
Intel Macs):

```sh
export PATH="/opt/homebrew/opt/coreutils/libexec/gnubin:/opt/homebrew/opt/findutils/libexec/gnubin:$PATH"
```

Check with `bash --version`, and run `./install.sh` again.

## Uninstall

```sh
./uninstall.sh      # or: make uninstall
```

This removes `~/.local/bin/git-check`. If you added a `PATH` line to your shell
configuration, you can keep it or remove it yourself.

## Contributing

Contributions are welcome. Before opening a pull request, run the linter and the tests:

```sh
make lint   # requires shellcheck
make test   # requires bats-core
```

CI runs both on every push and every pull request.

Commit messages follow the [gitmoji](https://gitmoji.dev) convention, with the Unicode
emoji as a prefix:

```text
✨ Add a new option
🐛 Fix detection of deleted upstreams
✅ Add tests for stashes
📝 Update README
```

## License

[MIT](LICENSE)
