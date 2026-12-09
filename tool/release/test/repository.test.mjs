import assert from "node:assert/strict"
import { existsSync, readdirSync, readFileSync } from "node:fs"
import { dirname, isAbsolute, join, relative, resolve } from "node:path"
import { fileURLToPath } from "node:url"
import { test } from "node:test"
import { load } from "js-yaml"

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

test("Issue Forms and Dependabot configuration parse and validate", () => {
  const ids = /^[a-zA-Z0-9_-]+$/
  for (const file of ["bug_report.yml", "feature_request.yml"]) {
    const form = load(read(`.github/ISSUE_TEMPLATE/${file}`))
    for (const key of ["name", "description", "title"]) assert.ok(form[key]?.trim(), `${file}: ${key}`)
    assert.ok(Array.isArray(form.labels) && form.labels.every(label => typeof label === "string"), file)
    assert.ok(Array.isArray(form.body) && form.body.length > 0, file)
    const seen = new Set()
    for (const field of form.body) {
      assert.ok(["markdown", "input", "textarea"].includes(field.type), file)
      if (field.type === "markdown") {
        assert.ok(field.attributes?.value?.trim(), file)
        continue
      }
      assert.equal(typeof field.id, "string", file)
      assert.match(field.id, ids, file)
      assert.ok(!seen.has(field.id), `${file}: duplicate ID ${field.id}`)
      seen.add(field.id)
      assert.ok(field.attributes?.label?.trim(), file)
      assert.equal(typeof field.validations?.required, "boolean", file)
    }
    assert.ok(seen.size > 0, file)
  }

  const issueConfig = load(read(".github/ISSUE_TEMPLATE/config.yml"))
  assert.equal(issueConfig.blank_issues_enabled, false)

  const dependabot = load(read(".github/dependabot.yml"))
  assert.equal(dependabot.version, 2)
  assert.deepEqual(dependabot.updates.map(update => [update["package-ecosystem"], update.directory]), [
    ["pub", "/"], ["github-actions", "/"], ["npm", "/tool/release"]
  ])
  for (const update of dependabot.updates) {
    assert.equal(update.schedule.interval, "weekly")
    assert.ok(Number.isInteger(update["open-pull-requests-limit"]) && update["open-pull-requests-limit"] > 0)
    const groups = Object.values(update.groups)
    assert.ok(groups.length && groups.every(group => group.patterns?.length))
  }
})

test("workflows have the required safe structure", () => {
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
  const releaseJobs = load(release).jobs
  assert.deepEqual(Object.entries(releaseJobs)
    .filter(([, job]) => job.permissions?.contents === "write")
    .map(([name]) => name), ["release", "android"])
  assert.match(release, /token: \$\{\{ github\.token \}\}/)
  assert.doesNotMatch(release, /pull_request_target/)
})

test("Android release uses the published commit and limits signing secrets to signing", () => {
  const ci = load(read(".github/workflows/ci.yml"))
  const release = load(read(".github/workflows/release.yml"))
  assert.equal(release.env.FLUTTER_VERSION, ci.env.FLUTTER_VERSION)
  assert.doesNotMatch(read(".github/workflows/ci.yml"), /XE_RATE_ANDROID_KEYSTORE/)
  const buildSteps = release.jobs.release.steps
  const signSteps = release.jobs.android.steps
  const steps = [...buildSteps, ...signSteps]
  assert.ok(steps.filter(step => step.uses?.startsWith("actions/checkout@")).every(step =>
    step.with["persist-credentials"] === false
  ))
  const checkout = steps.find(step => step.with?.path === "release-source")
  assert.equal(checkout.with.ref, "${{ steps.publish.outputs.commit }}")
  const build = steps.find(step => step.name === "Build Android APK from the release commit")
  assert.equal(build["working-directory"], "release-source")
  assert.match(build.run, /flutter pub get --enforce-lockfile/)
  assert.match(build.run, /flutter build apk --release --no-pub/)
  assert.equal(build.env.GH_TOKEN, undefined)
  for (const name of ["XE_RATE_ANDROID_KEYSTORE_BASE64", "XE_RATE_ANDROID_KEYSTORE_PASSWORD"]) {
    const references = steps.filter(step => Object.hasOwn(step.env ?? {}, name))
    assert.deepEqual(references.map(step => step.name), ["Sign and verify Android APK"])
    assert.equal(references[0].env[name], "${{ secrets." + name + " }}")
  }
  const artifact = buildSteps.find(step => step.uses?.startsWith("actions/upload-artifact@"))
  const download = signSteps.find(step => step.uses?.startsWith("actions/download-artifact@"))
  assert.equal(artifact.with.name, download.with.name)
  assert.equal(download.with["github-token"], undefined)
  assert.equal(download.with["run-id"], undefined)
  assert.equal(release.jobs.android.if, "needs.release.outputs.apk_built == 'true'")
  const check = buildSteps.find(step => step.id === "android")
  assert.match(check.run, /releases\/tags/)
  assert.match(check.run, /\.state == "starter" and \.size == 0/)
  assert.match(check.run, /Android APK is already attached/)
  const upload = steps.find(step => step.name === "Attach signed Android APK")
  assert.match(upload.run, /Release tag no longer points to the verified APK source/)
  assert.match(upload.run, /gh release upload/)
  assert.match(upload.run, /\.state == "starter" and \.size == 0/)
  assert.doesNotMatch(upload.run, /--clobber/)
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
  assert.deepEqual(load(policy).jobs["flutter-ci"].strategy.matrix.target, ["checks", "android", "ios"])
  assert.equal(existsSync(join(repository, "web/index.html")), false)
  for (const target of ["apk", "appbundle", "ios"]) {
    assert.match(policy, new RegExp(`flutter build ${target} --release`))
  }
  assert.match(policy, /flutter build ios --release --no-codesign/)
})

test("README shows the Flutter release version beside its links", () => {
  const manifest = load(read("pubspec.yaml"))
  const [version] = manifest.version.split("+")
  const readme = read("README.md")
  const rows = [...readme.matchAll(/<p align="center">([\s\S]*?)<\/p>/g)]
  const releaseRow = rows.find(([, row]) => row.includes(">Latest Release</a>"))?.[1]
  assert.ok(releaseRow)
  assert.ok(releaseRow.includes(`<strong>Version ${version}</strong>`))
  assert.match(releaseRow, /href="https:\/\/github\.com\/abdukabirov\/xe-rate\/releases\/latest">Latest Release<\/a>/)
  assert.match(releaseRow, /href="CHANGELOG\.md">Changelog<\/a>/)
  assert.equal((readme.match(/<strong>Version [^<]+<\/strong>/g) ?? []).length, 1)
})

test("local Markdown paths and section anchors resolve", () => {
  const files = [
    "README.md", "CONTRIBUTING.md", "CODE_OF_CONDUCT.md", "SECURITY.md",
    "CHANGELOG.md", "tool/README.md", ".github/pull_request_template.md"
  ]
  const withoutCode = content => content.replace(/^`{3}[\s\S]*?^`{3}[^\S\n]*$/gm, "")
  const anchors = content => {
    const found = new Set()
    for (const [, heading] of withoutCode(content).matchAll(/^\s{0,3}#{1,6}\s+(.+?)\s*#*\s*$/gm)) {
      const slug = heading.toLowerCase().replace(/[^\p{L}\p{N}\s_-]/gu, "").replace(/\s/g, "-")
      let anchor = slug
      for (let i = 1; found.has(anchor); i++) anchor = `${slug}-${i}`
      found.add(anchor)
    }
    for (const [, id] of content.matchAll(/<(?:a|h[1-6])\b[^>]*\b(?:id|name)=["']([^"']+)["']/gi)) found.add(id)
    return found
  }
  for (const file of files) {
    const content = withoutCode(read(file))
    const urls = [
      ...Array.from(content.matchAll(/\[[^\]]+\]\(\s*<?([^\s)>]+)>?(?:\s+["'][^)]*["'])?\s*\)/g), match => match[1]),
      ...Array.from(content.matchAll(/\b(?:href|src)=["']([^"']+)["']/gi), match => match[1])
    ]
    for (const target of urls) {
      if (/^(?:[a-z][a-z0-9+.-]*:|\/\/)/i.test(target)) continue
      const [targetPath, anchor] = target.split("#")
      const resolved = targetPath ? resolve(repository, dirname(file), decodeURIComponent(targetPath)) : join(repository, file)
      const fromRoot = relative(repository, resolved)
      assert.ok(!isAbsolute(fromRoot) && !fromRoot.startsWith(".."), `${file}: ${target}`)
      assert.ok(existsSync(resolved), `${file}: ${target}`)
      if (anchor && resolved.endsWith(".md")) {
        assert.ok(anchors(readFileSync(resolved, "utf8")).has(decodeURIComponent(anchor)), `${file}: ${target}`)
      }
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
