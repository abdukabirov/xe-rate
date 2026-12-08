import assert from "node:assert/strict"
import { existsSync, readdirSync, readFileSync } from "node:fs"
import { join, relative, resolve } from "node:path"
import { fileURLToPath } from "node:url"
import { test } from "node:test"

const repository = resolve(fileURLToPath(new URL("../../../", import.meta.url)))

const read = (file) => readFileSync(join(repository, file), "utf8")

test("repository governance files exist", () => {
  for (const file of [
    "README.md",
    "LICENSE",
    "CONTRIBUTING.md",
    "CODE_OF_CONDUCT.md",
    "SECURITY.md",
    ".github/ISSUE_TEMPLATE/bug_report.yml",
    ".github/ISSUE_TEMPLATE/feature_request.yml",
    ".github/ISSUE_TEMPLATE/config.yml",
    ".github/pull_request_template.md",
    ".github/dependabot.yml",
    ".github/workflows/ci.yml",
    ".github/workflows/release.yml"
  ]) {
    assert.equal(existsSync(join(repository, file)), true, file)
  }
  assert.deepEqual(readdirSync(join(repository, ".github/workflows")).sort(), ["ci.yml", "release.yml"])
})

test("issue forms and workflows have the required safe structure", () => {
  for (const file of [
    ".github/ISSUE_TEMPLATE/bug_report.yml",
    ".github/ISSUE_TEMPLATE/feature_request.yml"
  ]) {
    const content = read(file)
    assert.match(content, /^name:\s*.+$/m)
    assert.match(content, /^description:\s*.+$/m)
    assert.match(content, /^body:\s*$/m)
    assert.match(content, /^    id:\s*\S+$/m)
  }

  const issueConfig = read(".github/ISSUE_TEMPLATE/config.yml")
  assert.match(issueConfig, /^blank_issues_enabled:\s*false\s*$/m)

  const checks = read(".github/workflows/ci.yml")
  assert.doesNotMatch(checks, /pull_request_target/)
  assert.match(checks, /permissions:\s*\n\s+contents:\s+read/)
  assert.match(checks, /github\.event\.pull_request\.head\.sha/)
  assert.match(checks, /git rev-list --reverse \"\$BASE\.\.\$HEAD\"/)

  const ci = checks
  assert.doesNotMatch(ci, /pull_request_target/)
  assert.match(ci, /flutter-version: \$\{\{ env\.FLUTTER_VERSION \}\}/)
  assert.match(ci, /flutter pub get --enforce-lockfile/)

  const release = read(".github/workflows/release.yml")
  assert.match(release, /workflow_run:\s*\n\s+workflows: \[CI\]/)
  assert.match(release, /workflow_run\.conclusion == 'success'/)
  assert.match(release, /workflow_run\.event == 'push'/)
  assert.match(release, /workflow_run\.head_branch == 'main'/)
  assert.match(release, /workflow_run\.head_repository\.full_name == github\.repository/)
  assert.match(release, /"\$CI_SHA" == "\$current"/)
  assert.match(release, /"\$CI_WORKFLOW_ID" != "\$expected"/)
  assert.match(release, /workflow_dispatch:/)
  assert.match(release, /npm run release -- --recover "\$RECOVERY_TAG"/)
  assert.equal((release.match(/contents: write/g) ?? []).length, 1)
  assert.match(release, /token: \$\{\{ github\.token \}\}/)
  assert.doesNotMatch(release, /pull_request_target/)
})

test("contributor policy matches commitlint policy", () => {
  const contributing = read("CONTRIBUTING.md")
  const commitlint = read("tool/release/commitlint.config.mjs")
  for (const type of ["feat", "fix", "perf", "build", "ci", "docs", "test", "refactor", "style", "chore", "revert"]) {
    assert.match(commitlint, new RegExp(`"${type}"`))
  }
  assert.match(contributing, /Conventional Commits/)
  assert.match(contributing, /wip:/i)
  assert.match(contributing, /abdukabirov/)
})

test("CI reruns when a draft becomes ready or receives commits", () => {
  const policy = read(".github/workflows/ci.yml")
  assert.match(policy, /types: \[[^\n]*synchronize[^\n]*ready_for_review/)
  assert.match(policy, /converted_to_draft/)
  assert.match(policy, /title and commit-range validation deferred/)
  assert.match(policy, /if: github\.event_name == 'pull_request' && !github\.event\.pull_request\.draft/)
  assert.match(policy, /if: github\.event_name == 'push' \|\| !github\.event\.pull_request\.draft/)
  assert.deepEqual([...policy.matchAll(/^  (commit-policy|flutter-ci|repository-validation):$/gm)].map(([, name]) => name),
    ["commit-policy", "flutter-ci", "repository-validation"])
  for (const target of ["web", "apk", "appbundle", "ios"]) {
    assert.match(policy, new RegExp(`flutter build ${target} --release`))
  }
  assert.match(policy, /flutter build ios --release --no-codesign/)
})

test("local Markdown links resolve", () => {
  for (const file of ["README.md", "CONTRIBUTING.md", "CODE_OF_CONDUCT.md", "SECURITY.md"]) {
    const content = read(file)
    for (const [, target] of content.matchAll(/\[[^\]]+\]\(([^)]+)\)/g)) {
      if (/^(?:https?:|mailto:|#)/i.test(target)) continue
      const targetPath = target.split("#", 1)[0]
      const resolved = resolve(repository, file, "..", targetPath)
      assert.equal(existsSync(resolved), true, `${file}: ${target}`)
      assert.equal(relative(repository, resolved).startsWith(".."), false, `${file}: ${target}`)
    }
  }
})

test("Markdown files pass basic formatting checks", () => {
  for (const file of ["README.md", "CONTRIBUTING.md", "CODE_OF_CONDUCT.md", "SECURITY.md", ".github/pull_request_template.md"]) {
    const content = read(file)
    assert.doesNotMatch(content, /[ \t]+\r?$/m, `${file}: trailing whitespace`)
    assert.equal((content.match(/^```/gm) ?? []).length % 2, 0, `${file}: unbalanced code fence`)
  }
})
