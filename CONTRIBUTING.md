# Contributing to XE-Rate

Thanks for contributing to XE-Rate. Keep changes focused, preserve the existing
Flutter architecture, and include tests for behavior that changes.

## Development baseline

- Flutter 3.44.0 with Dart 3.12
- Java 17 for Android builds
- Dart Pub for application dependencies
- Node.js 24 only for `tool/release`

Run the relevant checks before opening a pull request:

```sh
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## Commits and pull requests

Start short-lived feature branches from the permanent integration branch,
`main`. Temporary commits, including WIP, are welcome during development.
Open a Draft PR for feedback and CI. Flutter and repository checks run in
Draft, and the commit-policy checks report that linting is deferred.

Before marking the PR ready, fetch the latest base and clean up your own
feature branch:

```sh
git fetch origin
git rebase -i --autosquash origin/main
```

Use `fixup` or `squash` to fold temporary commits into meaningful changes and
`reword` to correct messages. If your branch is already published, verify
that nobody else has updated it before using `git push --force-with-lease`
on that feature branch. Never rewrite `main` or a shared branch.

Once ready, the PR title and every commit must follow the
[commit policy](#commit-policy). Remove `wip:`
messages and use the standard breaking-change syntax where applicable.
Wait for the ready-state checks to finish before selecting **Rebase and merge**.

After GitHub confirms the PR was merged, the repository's automatic head
branch deletion setting cleans up eligible remote branches. Update locally:

```sh
git switch main
git pull --ff-only origin main
git fetch --prune origin
git branch -d <feature-branch>
```

Rebase and merge can change commit IDs. If `git branch -d` refuses, confirm
the PR was merged and inspect the branch for any additional work before
manually deleting it. Never delete `main` or automatically delete unmerged
branches.

### Commit policy

Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/).

Approved commit types are:

| Type | Use | Release impact |
|---|---|---|
| `feat` | New functionality | Minor |
| `fix` | Bug fixes | Patch |
| `perf` | Performance improvements | Patch |
| `build` | Build system or dependency changes | None by default |
| `ci` | CI/CD and GitHub Actions changes | None by default |
| `docs` | Documentation | None by default |
| `test` | Tests | None by default |
| `refactor` | Restructuring without behavior changes | None by default |
| `style` | Formatting and style | None by default |
| `chore` | Maintenance | None by default |
| `revert` | Reverting a previous change | None by default. Mark a breaking revert with `!` or a breaking footer |

Scopes are optional: `fix(exchange): correct rounding`. Use `!` after the type
or scope, or a `BREAKING CHANGE:` footer, to mark a major release.

The first release-worthy change produces `1.0.0` if there are no release tags.
The release workflow runs after successful CI on the current `main` push. It
updates `pubspec.yaml` (`MAJOR.MINOR.PATCH+BUILD`), the README version label
and the changelog, then tags the release as `vX.Y.Z`. Preserve the README
version label when editing the header. The first release keeps build `1`;
later releases increment it. See [release setup and recovery](tool/README.md#release-setup-and-recovery).

### GitHub repository settings

In **Settings → General → Pull Requests**, enable rebase merging and automatic
deletion of head branches. Disable merge commits and squash merging.
Use pull requests for collaboration and wait for `commit-policy`,
`repository-validation` and all four `flutter-ci` matrix entries
(`checks`, `web`, `android` and `ios`) before merging. Keep linear history
and block force pushes and branch deletion. The built-in release token needs
to fast-forward `main`; mandatory PRs or status checks on its generated
commit would block that push.

Use a clear pull request description, link related issues where applicable, and
keep unrelated changes in separate pull requests. Do not include secrets,
machine-specific paths, generated build output, or API keys.

User commits must use the project owner's verified Git identity:
`abdukabirov` and the configured verified Git email. Automated release commits
use `github-actions[bot]`. Do not add AI attribution or `Co-authored-by` trailers.
