# Development tooling

Run these commands from the repository root. Flutter application dependencies
use Dart Pub. The private Node.js 24 package in `tool/release` contains commit
policy and repository validation. The release script uses Node.js built-ins
and Git. Its publishing step does not require an npm install.

```sh
npm --prefix tool/release ci --ignore-scripts
npm --prefix tool/release run lint:commit -- --from origin/main --to HEAD
node --test tool/release/test/repository.test.mjs
npm --prefix tool/release test
```

The release tests preview changelog generation with fixture commits and
simulated Git commands and GitHub responses.

```sh
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-fatal-infos
flutter test --no-pub
flutter build web --release --no-pub
flutter build apk --release --no-pub
flutter build appbundle --release --no-pub
git diff --check
```

Use Flutter 3.44.0 (Dart 3.12) and Java 17 for Android. On macOS with Xcode,
also run `flutter build ios --release --no-codesign --no-pub`.

## GitHub settings

Use pull requests for collaboration and wait for the CI checks before merging.
Keep linear history and block force pushes and branch deletion.
Verify Dependency graph, secret scanning, push protection and private
vulnerability reporting under the repository security settings.

## Release setup and recovery

Release requires successful CI for the current `main` push. Only the publish
job receives `contents: write` on the built-in token. Keep linear history and
the bans on force pushes and branch deletion. The workflow needs permission to
fast-forward `main` and create `v*` tags. A mandatory PR or required check on
the generated commit blocks this push because the token cannot bypass rules.

The job pushes the bot commit and tag atomically and creates the GitHub Release
in the same run. Its token push does not trigger another CI run. If the atomic
push failed, rerun Release for the same CI SHA while it remains current.
If only publication failed, use **Actions → Release → Run workflow**, select
`main` and enter the existing `vX.Y.Z` tag. Recovery verifies the current
`main` tip is the matching prepared release and that the remote tag points
to it. Recovery only creates the missing GitHub Release or returns the
existing one. If `main` has advanced, inspect the release state before recovery.
