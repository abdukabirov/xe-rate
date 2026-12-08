import assert from "node:assert/strict"
import { test } from "node:test"
import { classify, publishGitHub, runRelease } from "../release.mjs"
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

test("release versions, atomic push and GitHub API retry without duplicate writes", async () => {
  const files = new Map([["pubspec.yaml", "version: 1.0.0+1\n"], ["CHANGELOG.md", "# Changelog\n"]])
  const tags = new Map()
  const releases = new Map()
  const identity = "fixture[bot] <1+fixture[bot]@users.noreply.github.com>"
  const sha = "a".repeat(40)
  let head = "input", remote = head, subject = "docs: initial", log = subject
  let commits = 0, pushes = 0, posts = 0, rejectPush = false, rejectPublish = false
  let localTag
  const git = (...args) => {
    switch (args[0]) {
      case "var": return identity + " 1 +0000"
      case "branch": return "main"
      case "status": return ""
      case "rev-parse": return args[1] === "HEAD" ? head : localTag?.[1]
      case "ls-remote": {
        const ref = args[2]
        if (ref === "refs/heads/main") return remote + "\t" + ref
        const target = tags.get(ref.replace("refs/tags/", ""))
        return target ? target + "\t" + ref : ""
      }
      case "log": return args.includes("--format=%s") ? subject : `${sha}\0${log}\0`
      case "tag":
        if (args[1] === "--merged") return [...tags.keys()].reverse().join("\n")
        if (args[1] === "--list") return localTag?.[0] === args[2] ? args[2] : ""
        localTag = [args[1], head]
        return ""
      case "add": return ""
      case "commit": commits++; subject = args[2]; head = "release" + commits; return ""
      case "push":
        assert.deepEqual(args.slice(0, 4), ["push", "--atomic", "origin", "HEAD:refs/heads/main"])
        assert.equal(args[4], `refs/tags/${localTag[0]}:refs/tags/${localTag[0]}`)
        if (rejectPush) throw new Error("atomic push rejected")
        remote = head
        tags.set(...localTag)
        pushes++
        return ""
      default: throw new Error(args.join(" "))
    }
  }
  const release = (expectedHead = head, recoveryTag) => runRelease({
    cwd: ".", git, identity, expectedHead, recoveryTag, repository: "example/xe-rate",
    read: async path => files.get(path),
    write: async (path, contents) => files.set(path, contents),
    publish: release => publishGitHub({
      ...release, repository: "example/xe-rate", token: "fixture",
      request: async (url, options) => {
        if (!options.method) {
          const existing = releases.get(url.split("/").at(-1))
          return existing ? Response.json(existing) : new Response(null, { status: 404 })
        }
        if (rejectPublish) throw new Error("network failure")
        const body = JSON.parse(options.body)
        assert.equal(body.name, release.gitTag)
        assert.equal(body.tag_name, release.gitTag)
        assert.equal(body.body, release.notes)
        const [, currentEntry] = files.get("CHANGELOG.md").split(/^## /m)
        assert.equal(body.body, `## ${currentEntry.trimEnd()}`)
        assert.equal(tags.get(release.gitTag), remote)
        assert.equal(releases.has(release.gitTag), false)
        const response = { html_url: `https://example.invalid/${release.gitTag}` }
        posts++
        releases.set(release.gitTag, response)
        return Response.json(response, { status: 201 })
      }
    })
  })

  assert.equal(await release("obsolete"), false)
  assert.equal(await release(), false)
  await assert.rejects(release(head, "v1.0.0"), /prepared release/)
  for (const [message, version, build, previousTag] of [
    ["feat: add rates", "1.0.0", 1],
    ["perf: speed up startup", "1.0.1", 2, "v1.0.0"],
    ["feat: add currencies", "1.1.0", 3, "v1.0.1"],
    ["fix: change response\n\nBREAKING CHANGE: remove old field", "2.0.0", 4, "v1.1.0"]
  ]) {
    remote = head = "input-" + version
    subject = message.split("\n")[0]
    log = message
    const previousHistory = files.get("CHANGELOG.md").slice("# Changelog\n".length).trimStart()
    if (build === 1) {
      const before = new Map(files)
      rejectPush = true
      await assert.rejects(release(), /atomic push rejected/)
      assert.equal(remote, "input-" + version)
      assert.equal(tags.size, 0)
      assert.equal(posts, 0)
      // A rerun checks out the original CI SHA with the original files.
      head = remote
      subject = message
      localTag = undefined
      for (const [path, content] of before) files.set(path, content)
      rejectPush = false
    }
    if (build === 2) {
      rejectPublish = true
      await assert.rejects(release(), /network failure/)
      rejectPublish = false
    }
    if (build === 2) {
      const counters = [commits, pushes, posts]
      const tag = `v${version}`
      await assert.rejects(release("obsolete", tag), /current origin\/main/)
      await assert.rejects(release(head, "v9.9.9"), /prepared release/)
      tags.delete(tag)
      await assert.rejects(release(head, tag), /existing remote tag/)
      tags.set(tag, "other-commit")
      await assert.rejects(release(head, tag), /already exists on origin/)
      tags.set(tag, head)
      assert.deepEqual([commits, pushes, posts], counters)
    }
    const result = await release(head, build === 2 ? `v${version}` : undefined)
    assert.equal(result.version, version)
    assert.equal(result.gitTag, "v" + version)
    assert.equal(files.get("pubspec.yaml"), `version: ${version}+${build}\n`)
    const changelog = files.get("CHANGELOG.md")
    const date = new Date().toISOString().slice(0, 10)
    const title = previousTag
      ? `[${version}](https://github.com/example/xe-rate/compare/${previousTag}...v${version})`
      : version
    assert.ok(changelog.startsWith(`# Changelog\n\n## ${title} (${date})\n\n`))
    assert.equal(changelog.split(`## ${title} (`).length, 2)
    assert.ok(changelog.endsWith(previousHistory))
    assert.ok(changelog.includes(
      `### ${classify(message).section}\n\n* ${classify(message).description} ([aaaaaaa](https://github.com/example/xe-rate/commit/${sha}))`
    ))
    if (!previousTag) assert.doesNotMatch(changelog, /\/compare\//)
    assert.doesNotMatch(changelog, /## Unreleased/)
    assert.equal(subject, `chore(release): ${version}`)
    const beforeRetry = [commits, pushes, posts]
    assert.deepEqual(await release(), result)
    assert.deepEqual(await release(head, result.gitTag), result)
    if (build === 1) {
      const legacy = changelog.replace(`## ${version} (${date})`, `## [${version}] - ${date}`)
      files.set("CHANGELOG.md", legacy)
      assert.deepEqual(await release(head, result.gitTag), result)
      assert.equal(files.get("CHANGELOG.md"), legacy)
    }
    assert.deepEqual([commits, pushes, posts], beforeRetry)
  }
  assert.equal(pushes, 4)
  assert.equal(posts, 4)
})

test("classifies Conventional Commits and breaking footers", () => {
  assert.equal(classify("fix(api): correct rounding").rank, 1)
  assert.equal(classify("perf: speed up startup").rank, 1)
  assert.equal(classify("feat: add rates").rank, 2)
  assert.equal(classify("feat(api)!: change response").rank, 3)
  assert.equal(classify("docs: describe API\n\nBREAKING CHANGE: remove old endpoint").rank, 3)
  assert.equal(classify("docs: describe API"), null)
})
