import { fileURLToPath } from "node:url"

const conventionalCommits = { preset: "conventionalcommits" }
const flutterVersion = fileURLToPath(new URL("flutter-version.mjs", import.meta.url))
const changelog = fileURLToPath(new URL("changelog.mjs", import.meta.url))

export const releaseConfig = {
  branches: ["main"],
  tagFormat: "v${version}",
  plugins: [
    ["@semantic-release/commit-analyzer", conventionalCommits],
    ["@semantic-release/release-notes-generator", conventionalCommits],
    [changelog, { changelogFile: "CHANGELOG.md", changelogTitle: "# Changelog" }],
    flutterVersion,
    ["@semantic-release/git", {
      assets: ["pubspec.yaml", "CHANGELOG.md"],
      message: "chore(release): ${nextRelease.version} [skip ci]"
    }],
    ["@semantic-release/github", {
      successCommentCondition: false,
      failCommentCondition: false,
      releasedLabels: false
    }]
  ]
}
