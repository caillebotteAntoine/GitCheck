# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.3.0] - 2026-12-07

### Added

- `-P` / `--push` option: before the report, lists then pushes every local branch
  that has commits to push and nothing to pull, to its own upstream and never forced.
  A failed push is reported as `❌ push failed`.

## [1.2.1] - 2026-12-03

### Changed

- `--pull` now updates the repositories before the report, so the report shows the
  state after the pull. A failed pull is reported as `❌ pull failed`.

## [1.2.0] - 2026-12-03

### Added

- `-p` / `--pull` option: after the report, lists then fast-forwards every repository
  with no uncommitted change and no commit to push whose checked-out branch is behind
  its upstream. `--help` is accepted as a long form of `-h`.

### Fixed

- Repositories inside Python virtual environments (`.venv`, `venv`, `.tox`, `.nox`),
  such as git dependencies installed by Poetry or pip, are no longer scanned.

## [1.1.0] - 2026-12-02

### Changed

- Status markers are now full emoji: ✅ ⚠️ ⬆️ ⬇️ 🚫 🗑️ 📦 📍 ❌, plus 🔁 while fetching
  and ✅ / ❗ in the summary.
- A branch that is both ahead and behind its upstream is now reported on a single
  `↕️ diverged` line instead of two separate lines.

## [1.0.0] - 2026-12-02

### Added

- `git-check` script: finds every git repository under a directory and reports
  uncommitted changes, commits to push or pull on all local branches, branches with no
  upstream or a deleted upstream, stashes, detached HEAD and failed fetches.
- Options `-n` (no fetch), `-q` (quiet), `-j JOBS` (parallel fetches) and `-h` (help).
- Exit codes: `0` all clean, `1` at least one repository needs attention, `2` usage error.
- `install.sh` and `uninstall.sh` for a local install into `~/.local/bin`.
- Makefile with `install`, `uninstall`, `lint`, `test` and `help` targets.
- bats-core test suite and GitHub Actions CI (ShellCheck and tests).

[1.3.0]: https://github.com/caillebotteAntoine/GitCheck/compare/v1.2.1...v1.3.0
[1.2.1]: https://github.com/caillebotteAntoine/GitCheck/compare/v1.2.0...v1.2.1
[1.2.0]: https://github.com/caillebotteAntoine/GitCheck/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/caillebotteAntoine/GitCheck/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/caillebotteAntoine/GitCheck/releases/tag/v1.0.0
