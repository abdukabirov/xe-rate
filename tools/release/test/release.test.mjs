import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import { mkdtemp, rm, writeFile } from "node:fs/promises"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { test } from "node:test"
import { pathToFileURL } from "node:url"
import semanticRelease from "semantic-release"
import { releaseConfig } from "../config.mjs"
import { updateVersion } from "../flutter-version.mjs"

test("updates the Flutter version and preserves formatting and the build on retry", () => {
  const before = "name: x_rate\r\nversion: 1.9.4+11 # Flutter\r\n"
  const after = "name: x_rate\r\nversion: 2.0.0+12 # Flutter\r\n"
  assert.equal(updateVersion(before, "2.0.0"), after)
  assert.equal(updateVersion(after, "2.0.0"), after)
})

test("rejects missing, duplicate and malformed version declarations", () => {
  for (const manifest of [
    "name: x_rate\n",
    "version: 1.0.0\n",
    "version: 1.0.0+1\nversion: 1.0.1+2\n"
  ]) {
    assert.throws(() => updateVersion(manifest, "1.0.1"), /pubspec.yaml/)
  }
  assert.throws(() => updateVersion("version: 1.0.0+1\n", "2.0.0-rc.1"), /stable release/)
})

test("releases to a disposable local remote", async (t) => {
  const fixture = await mkdtemp(join(tmpdir(), "xe-rate-release-"))
  t.after(() => rm(fixture, { recursive: true, force: true }))
  const remote = join(fixture, "remote.git")
  let cwd = join(fixture, "checkout")
  const publisher = join(fixture, "publisher.mjs")
  const env = {
    PATH: process.env.PATH,
    SystemRoot: process.env.SystemRoot,
    GIT_CONFIG_NOSYSTEM: "1",
    GIT_CONFIG_GLOBAL: process.platform === "win32" ? "NUL" : "/dev/null",
    GIT_AUTHOR_NAME: "Release Fixture",
    GIT_AUTHOR_EMAIL: "release@example.invalid",
    GIT_COMMITTER_NAME: "Release Fixture",
    GIT_COMMITTER_EMAIL: "release@example.invalid"
  }
  const git = (...args) => execFileSync("git", args, { cwd, env, encoding: "utf8" }).trim()
  execFileSync("git", ["init", "--quiet", "--bare", "--initial-branch=main", remote], { env })
  execFileSync("git", ["clone", "--quiet", remote, cwd], { env })
  // Keep the production preparation plugins and replace the external publisher.
  await writeFile(publisher, `
    export function publish(_options, { nextRelease }) {
      return { name: nextRelease.gitTag, url: "https://example.invalid/" + nextRelease.gitTag }
    }
  `)
  const options = {
    ...releaseConfig,
    ci: false,
    repositoryUrl: pathToFileURL(remote).href,
    plugins: [...releaseConfig.plugins.slice(0, -1), publisher]
  }
  await writeFile(join(cwd, "pubspec.yaml"), "name: x_rate\nversion: 1.0.0+1\n")
  await writeFile(join(cwd, "CHANGELOG.md"), "# Changelog\n")
  git("add", ".")
  git("commit", "--quiet", "-m", "Initial Flutter app")

  async function submit(message) {
    git("commit", "--quiet", "--allow-empty", "-m", message)
    git("push", "--quiet", "origin", "main")
    return semanticRelease(options, { cwd, env })
  }

  assert.equal(await submit("chore: configure release tooling"), false)
  assert.equal(git("tag"), "")

  const cases = [
    ["feat: add rates", "1.0.0", 1],
    ["fix: correct rounding", "1.0.1", 2],
    ["feat: add currencies", "1.1.0", 3],
    ["feat!: change currency identifiers", "2.0.0", 4]
  ]
  for (const [message, version, build] of cases) {
    const tag = `v${version}`
    let result
    if (version === "1.0.1") {
      const hook = join(remote, "hooks", "update")
      await writeFile(hook, '#!/bin/sh\ncase "$1" in refs/tags/v1.0.1) exit 1;; esac\nexit 0\n',
        { mode: 0o755 })
      await assert.rejects(submit(message), /hook declined|failed to push/)
      const releaseCommit = git("rev-parse", "HEAD")
      const preparedChangelog = git("show", "HEAD:CHANGELOG.md")
      assert.equal(git("ls-remote", "origin", `refs/tags/${tag}`), "")
      assert.ok(git("ls-remote", "origin", "refs/heads/main").startsWith(releaseCommit))
      await rm(hook)

      cwd = join(fixture, "retry-checkout")
      execFileSync("git", ["clone", "--quiet", remote, cwd], { env })
      result = await semanticRelease(options, { cwd, env })
      assert.equal(git("rev-parse", "HEAD"), releaseCommit, "retry should reuse the release commit")
      assert.equal(git("show", "HEAD:CHANGELOG.md"), preparedChangelog)
    } else {
      result = await submit(message)
    }
    assert.equal(result.nextRelease.version, version)
    assert.ok(result.releases.some((release) => release.url === `https://example.invalid/${tag}`))
    assert.equal(git("rev-parse", tag), git("rev-parse", "HEAD"))
    assert.match(git("ls-remote", "origin", `refs/tags/${tag}`), new RegExp(git("rev-parse", tag)))
    assert.match(git("show", `${tag}:pubspec.yaml`), new RegExp(`version: ${version.replaceAll(".", "\\.")}\\+${build}`))
    assert.ok(git("show", `${tag}:CHANGELOG.md`).includes(version))
    assert.equal(git("log", "-1", "--format=%s"), `chore(release): ${version} [skip ci]`)
    assert.equal(git("log", "-1", "--format=%an <%ae>|%cn <%ce>"),
      "Release Fixture <release@example.invalid>|Release Fixture <release@example.invalid>")
  }
  assert.equal(await submit("docs: clarify supported currencies"), false)
  for (const [, version] of cases) {
    assert.ok(git("show", "HEAD:CHANGELOG.md").includes(version))
  }
})
