const approvedTypes = [
  "feat",
  "fix",
  "perf",
  "build",
  "ci",
  "docs",
  "test",
  "refactor",
  "style",
  "chore",
  "revert"
]

const noWip = ({ subject }) => [
  !/^wip(?:\b|:|\s)/i.test(subject ?? ""),
  "WIP subjects are not allowed"
]

export default {
  extends: ["@commitlint/config-conventional"],
  defaultIgnores: false,
  plugins: [{ rules: { "no-wip": noWip } }],
  rules: {
    "body-max-line-length": [0],
    "type-enum": [2, "always", approvedTypes],
    "subject-empty": [2, "never"],
    "no-wip": [2, "always"]
  }
}
