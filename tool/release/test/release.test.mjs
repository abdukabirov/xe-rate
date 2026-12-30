import assert from "node:assert/strict"
import { test } from "node:test"
import { classify, formatGitHubNotes, publishGitHub, runRelease } from "../release.mjs"

test("formats GitHub notes separately and credits a linked PR author", async () => {
  const repository = "example/xe-rate"
  const sha = "a".repeat(40)
  const base = `https://github.com/${repository}`
  const entry = `* Fix rounding (#6) ([aaaaaaa](${base}/commit/${sha}))`
  const compare = `${base}/compare/v1.0.0...v1.0.1`
  const notes = `## [1.0.1](${compare}) (2026-12-08)\n\n### Fixed\n\n${entry}`
  assert.equal(await formatGitHubNotes(notes, repository, async commit => {
    assert.equal(commit, sha)
    return { number: 6, user: { login: "contributor" } }
  }), `### Fixed\n\n${entry.replace(" (#6)", "")} in [#6](${base}/pull/6) by @contributor\n\n**Full Changelog**: ${compare}`)
  assert.equal(await formatGitHubNotes("## 1.0.0 (2026-12-08)\n\n### Fixed\n\n* First fix", repository),
    "### Fixed\n\n* First fix")
})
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
  const readme = '<strong>Version 1.0.0</strong> | <a href="CHANGELOG.md">Changelog</a>\r\n'
  const files = new Map([
    ["pubspec.yaml", "version: 1.0.0+1\n"],
    ["CHANGELOG.md", "# Changelog\n"],
    ["README.md", readme]
  ])
  let readmeWrites = 0
  const tags = new Map()
  const snapshots = new Map()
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
      case "log": {
        if (args[2] === "--format=%s") return args[3] ? snapshots.get(args[3]).subject : subject
        return `${sha}\0${log}\0`
      }
      case "show": {
        const [commit, path] = args[1].split(":")
        return snapshots.get(commit).files.get(path)
      }
      case "merge-base":
        assert.equal(args[1], "--is-ancestor")
        assert.equal(args[3], head)
        if (!snapshots.has(args[2])) throw Object.assign(new Error("not ancestor"), { status: 1 })
        return ""
      case "tag":
        if (args[1] === "--merged") return [...tags.keys()].reverse().join("\n")
        if (args[1] === "--list") return localTag?.[0] === args[2] ? args[2] : ""
        localTag = [args[1], head]
        return ""
      case "add":
        assert.deepEqual(args, ["add", "--", "CHANGELOG.md", "pubspec.yaml", "README.md"])
        return ""
      case "commit": commits++; subject = args[2]; head = "release" + commits; return ""
      case "push":
        assert.deepEqual(args.slice(0, 4), ["push", "--atomic", "origin", "HEAD:refs/heads/main"])
        assert.equal(args[4], `refs/tags/${localTag[0]}:refs/tags/${localTag[0]}`)
        if (rejectPush) throw new Error("atomic push rejected")
        remote = head
        tags.set(...localTag)
        snapshots.set(head, { subject, files: new Map(files) })
        pushes++
        return ""
      default: throw new Error(args.join(" "))
    }
  }
  const release = (expectedHead = head, recoveryTag) => runRelease({
    cwd: ".", git, identity, expectedHead, recoveryTag, repository: "example/xe-rate",
    read: async path => files.get(path),
    write: async (path, contents) => {
      if (path === "README.md") readmeWrites++
      files.set(path, contents)
    },
    publish: release => publishGitHub({
      ...release, repository: "example/xe-rate", token: "fixture",
      request: async (url, options) => {
        if (!options.method) {
          if (url.endsWith("/pulls")) return Response.json([])
          if (url.endsWith("/latest")) {
            assert.equal(release.recovery, true)
            return Response.json({ tag_name: [...releases.keys()].at(-1) })
          }
          const existing = releases.get(url.split("/").at(-1))
          return existing ? Response.json(existing) : new Response(null, { status: 404 })
        }
        if (rejectPublish) throw new Error("network failure")
        const body = JSON.parse(options.body)
        assert.equal(body.make_latest, release.recovery ? "true" : undefined)
        assert.equal(body.name, release.gitTag)
        assert.equal(body.tag_name, release.gitTag)
        const [, currentEntry] = files.get("CHANGELOG.md").split(/^## /m)
        assert.equal(release.notes, `## ${currentEntry.trimEnd()}`)
        assert.match(body.body, /^### /)
        if (release.gitTag !== "v1.0.0") assert.match(body.body, /\*\*Full Changelog\*\*:/)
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
  await assert.rejects(release(head, "v1.0.0"), /existing remote tag/)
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
      const counters = [commits, pushes, posts, readmeWrites]
      const tag = `v${version}`
      await assert.rejects(release("obsolete", tag), /current origin\/main/)
      await assert.rejects(release(head, "v9.9.9"), /existing remote tag/)
      tags.delete(tag)
      await assert.rejects(release(head, tag), /existing remote tag/)
      tags.set(tag, "other-commit")
      await assert.rejects(release(head, tag), /reachable from main/)
      tags.set(tag, head)
      assert.deepEqual([commits, pushes, posts, readmeWrites], counters)
    }
    const result = await release(head, build === 2 ? `v${version}` : undefined)
    assert.equal(result.version, version)
    assert.equal(result.gitTag, "v" + version)
    assert.equal(files.get("pubspec.yaml"), `version: ${version}+${build}\n`)
    assert.equal(files.get("README.md"), readme.replace("1.0.0", version))
    assert.equal(readmeWrites, build - 1)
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
    const beforeRetry = [commits, pushes, posts, readmeWrites]
    assert.deepEqual(await release(), result)
    assert.deepEqual(await release(head, result.gitTag), result)
    if (build === 1) {
      const legacy = changelog.replace(`## ${version} (${date})`, `## [${version}] - ${date}`)
      snapshots.get(head).files.set("CHANGELOG.md", legacy)
      assert.deepEqual(await release(head, result.gitTag), result)
      assert.equal(files.get("CHANGELOG.md"), changelog)
    }
    assert.deepEqual([commits, pushes, posts, readmeWrites], beforeRetry)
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

test("classifies a breaking footer with a multi-paragraph value", () => {
  const message = "fix: change response\n\nExplain why.\n\nRefs: #42\nBREAKING CHANGE: remove old field\n\nUse the new field instead."
  assert.equal(classify(message).rank, 3)
  assert.equal(classify("fix: adjust response\n\nThe docs quote this marker:\nBREAKING CHANGE: example only").rank, 1)
})

test("recovers a previously tagged release after main advances without writing to Git", async () => {
  const releaseCommit = "a".repeat(40)
  const head = "b".repeat(40)
  const gitTag = "v1.2.3"
  const ref = `refs/tags/${gitTag}`
  const notes = "## 1.2.3 (2026-12-08)\n\n### Fixed\n\n* Correct rounding"
  const identity = "fixture[bot] <1+fixture[bot]@users.noreply.github.com>"
  let remoteTag = releaseCommit
  let isAncestor = true
  let subject = "chore(release): 1.2.3"
  let manifest = "version: 1.2.3+4\n"
  let changelog = `# Changelog\n\n${notes}\n`
  const publications = []
  const git = (...args) => {
    switch (args[0]) {
      case "var": return `${identity} 1 +0000`
      case "branch": return "main"
      case "status": return ""
      case "rev-parse": return head
      case "ls-remote":
        if (args[2] === "refs/heads/main") return `${head}\trefs/heads/main`
        assert.deepEqual(args, ["ls-remote", "origin", ref, `${ref}^{}`])
        return remoteTag ? `${"c".repeat(40)}\t${ref}\n${remoteTag}\t${ref}^{}` : ""
      case "merge-base":
        assert.deepEqual(args, ["merge-base", "--is-ancestor", releaseCommit, head])
        if (!isAncestor) throw Object.assign(new Error("not ancestor"), { status: 1 })
        return ""
      case "log":
        assert.deepEqual(args, ["log", "-1", "--format=%s", releaseCommit])
        return subject
      case "show": {
        const [commit, path] = args[1].split(":")
        assert.equal(commit, releaseCommit)
        if (path === "CHANGELOG.md") return changelog.trimEnd()
        if (path === "pubspec.yaml") return manifest.trimEnd()
        break
      }
    }
    assert.fail(`Unexpected Git command: ${args.join(" ")}`)
  }
  const recover = tag => runRelease({
    cwd: ".", git, identity, expectedHead: head, recoveryTag: tag,
    read: () => assert.fail("Recovery must read tagged files"),
    write: () => assert.fail("Recovery must not write files"),
    publish: release => {
      publications.push(release)
      return "https://example.invalid/v1.2.3"
    }
  })

  await assert.rejects(recover("v01.2.3"), /stable release tag/)
  remoteTag = ""
  await assert.rejects(recover(gitTag), /existing remote tag/)
  remoteTag = releaseCommit
  isAncestor = false
  await assert.rejects(recover(gitTag), /reachable from main/)
  isAncestor = true
  subject = "chore(release): 1.2.4"
  await assert.rejects(recover(gitTag), /match the tagged release commit/)
  subject = "chore(release): 1.2.3"
  manifest = "version: 1.2.4+5\n"
  await assert.rejects(recover(gitTag), /release files do not match/)
  manifest = "version: 1.2.3+4\n"
  changelog += "\n## 1.2.3 (2026-12-07)\n"
  await assert.rejects(recover(gitTag), /release files do not match/)
  changelog = `# Changelog\n\n${notes}\n`
  assert.deepEqual(publications, [])
  assert.deepEqual(await recover(gitTag), { version: "1.2.3", gitTag, published: "https://example.invalid/v1.2.3", commit: releaseCommit })
  assert.deepEqual(publications, [{ version: "1.2.3", gitTag, notes, recovery: true }])
})

test("only makes a recovered release latest if it has a newer stable version", async () => {
  const gitTag = "v1.10.0"
  const endpoint = "https://api.github.com/repos/example/xe-rate/releases"
  for (const [latestTag, expected] of [
    ["v1.11.0", "false"],
    ["v1.9.10", "true"],
    ["manual-tag", "false"],
    [null, "true"]
  ]) {
    const calls = []
    const result = await publishGitHub({
      repository: "example/xe-rate", token: "fixture", gitTag, notes: "Notes", recovery: true,
      request: async (url, options) => {
        calls.push([options.method ?? "GET", url])
        switch (url) {
          case endpoint + "/tags/" + gitTag: return new Response(null, { status: 404 })
          case endpoint + "/latest":
            return latestTag ? Response.json({ tag_name: latestTag }) : new Response(null, { status: 404 })
          case endpoint:
            assert.equal(JSON.parse(options.body).make_latest, expected)
            return Response.json({ html_url: "https://example.invalid/" + gitTag }, { status: 201 })
          default: assert.fail(url)
        }
      }
    })
    assert.equal(result, "https://example.invalid/" + gitTag)
    assert.deepEqual(calls, [["GET", endpoint + "/tags/" + gitTag], ["GET", endpoint + "/latest"], ["POST", endpoint]])
  }
})

test("leaves an existing recovery alone and aborts creation if latest lookup fails", async () => {
  const gitTag = "v1.10.0"
  const endpoint = "https://api.github.com/repos/example/xe-rate/releases"
  const config = { repository: "example/xe-rate", token: "fixture", gitTag, notes: "Notes", recovery: true }
  const existing = "https://example.invalid/" + gitTag
  assert.equal(await publishGitHub({
    ...config,
    request: async (url, options) => {
      assert.equal(url, endpoint + "/tags/" + gitTag)
      assert.equal(options.method, undefined)
      return Response.json({ html_url: existing })
    }
  }), existing)

  await assert.rejects(publishGitHub({
    ...config,
    request: async (url, options) => {
      assert.equal(options.method, undefined)
      if (url === endpoint + "/tags/" + gitTag) return new Response(null, { status: 404 })
      assert.equal(url, endpoint + "/latest")
      return new Response(null, { status: 503 })
    }
  }), /latest release lookup failed: HTTP 503/)
})
