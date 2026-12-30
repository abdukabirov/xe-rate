import { execFileSync } from "node:child_process"
import { appendFile, readFile, writeFile } from "node:fs/promises"
import { join, resolve } from "node:path"
import { fileURLToPath } from "node:url"
import { updateVersion } from "./flutter-version.mjs"

const stable = "(?:0|[1-9][0-9]*)"
const versionPattern = `${stable}\\.${stable}\\.${stable}`
const releaseSubject = new RegExp(`^chore\\(release\\): (${versionPattern})(?: \\[skip ci\\])?$`)
const releaseTag = new RegExp(`^v(${versionPattern})$`)
const readmeVersion = new RegExp(`<strong>Version ${versionPattern}</strong>`, "g")

export function classify(message) {
  const [subject, ...body] = message.split(/\r?\n/)
  const match = /^([a-z]+)(?:\([^()\r\n]+\))?(!)?: (\S.*)$/.exec(subject)
  if (!match) return null
  const [, type, breaking, description] = match
  const bodyText = body.slice(1).join("\n")
  const footerStart = bodyText.search(/(?:^|\n\n)(?:BREAKING(?: CHANGE|-CHANGE): |[A-Za-z0-9-]+(?:: | #))\S/)
  const hasBreakingFooter = body[0] === "" && footerStart !== -1 &&
    /^BREAKING(?: CHANGE|-CHANGE): \S/m.test(bodyText.slice(footerStart))
  if (breaking || hasBreakingFooter) {
    return { rank: 3, section: "Changed", description }
  }
  if (type === "feat") return { rank: 2, section: "Added", description }
  if (type === "fix") return { rank: 1, section: "Fixed", description }
  if (type === "perf") return { rank: 1, section: "Changed", description }
  return null
}

function nextVersion(previous, rank) {
  if (!previous) return "1.0.0"
  let [major, minor, patch] = previous.split(".").map(BigInt)
  if (rank === 3) [major, minor, patch] = [major + 1n, 0n, 0n]
  if (rank === 2) [minor, patch] = [minor + 1n, 0n]
  if (rank === 1) patch += 1n
  return `${major}.${minor}.${patch}`
}

function releaseNotes(changes, repository) {
  if (!/^[\w.-]+\/[\w.-]+$/.test(repository ?? "")) throw new Error("Expected a GitHub repository for commit links")
  return ["Added", "Changed", "Fixed"].flatMap(section => {
    const items = changes.filter(change => change.section === section)
    return items.length ? [
      `### ${section}`, "",
      ...items.map(({ description, sha }) => `* ${description} ([${sha.slice(0, 7)}](https://github.com/${repository}/commit/${sha}))`),
      ""
    ] : []
  }).join("\n").trimEnd()
}

function findEntries(changelog, version) {
  return changelog.split(/^## /m).slice(1).filter(entry =>
    entry.startsWith(`${version} (`) || entry.startsWith(`[${version}](`) ||
    entry.startsWith(`[${version}] - `))
}

function preparedNotes(changelog, manifest, version) {
  const entries = findEntries(changelog, version)
  if (entries.length !== 1 || updateVersion(manifest, version) !== manifest) {
    throw new Error("Prepared release files do not match the release commit")
  }
  return `## ${entries[0].trimEnd()}`
}

function remoteTagCommit(git, ref) {
  const tags = git("ls-remote", "origin", ref, `${ref}^{}`)
  if (!tags) return undefined
  const refs = new Map(tags.split(/\r?\n/).map(line => line.split("\t").reverse()))
  return refs.get(`${ref}^{}`) ?? refs.get(ref)
}

export async function runRelease({
  cwd, env, publish, identity, expectedHead, recoveryTag, repository,
  git = (...args) => execFileSync("git", args, { cwd, env, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }).trimEnd(),
  read = readFile,
  write = writeFile
}) {
  for (const role of ["AUTHOR", "COMMITTER"]) {
    if (!git("var", `GIT_${role}_IDENT`).startsWith(`${identity} `)) throw new Error(`Unexpected Git ${role} identity`)
  }
  if (git("branch", "--show-current") !== "main" || git("status", "--porcelain")) {
    throw new Error("Release requires a clean main checkout")
  }
  const head = git("rev-parse", "HEAD")
  if (head !== expectedHead || !git("ls-remote", "origin", "refs/heads/main").startsWith(`${head}\t`)) {
    if (recoveryTag !== undefined) throw new Error("Recovery requires the current origin/main")
    return false
  }

  if (recoveryTag !== undefined) {
    const version = releaseTag.exec(recoveryTag)?.[1]
    if (!version) throw new Error("Recovery requires a stable release tag (vX.Y.Z)")
    const target = remoteTagCommit(git, `refs/tags/${recoveryTag}`)
    if (!target) throw new Error("Recovery requires an existing remote tag")
    try {
      git("merge-base", "--is-ancestor", target, head)
    } catch (error) {
      if (error.status !== 1) throw error
      throw new Error("Recovery tag must point to a commit reachable from main")
    }
    if (releaseSubject.exec(git("log", "-1", "--format=%s", target))?.[1] !== version) {
      throw new Error("Recovery tag must match the tagged release commit")
    }
    const taggedChangelog = git("show", `${target}:CHANGELOG.md`).replaceAll("\r\n", "\n")
    const taggedManifest = git("show", `${target}:pubspec.yaml`)
    const notes = preparedNotes(taggedChangelog, taggedManifest, version)
    const published = await publish({ version, gitTag: recoveryTag, notes, recovery: true })
    return { version, gitTag: recoveryTag, published, commit: target }
  }

  const changelogPath = join(cwd, "CHANGELOG.md")
  const manifestPath = join(cwd, "pubspec.yaml")
  const changelog = (await read(changelogPath, "utf8")).replaceAll("\r\n", "\n")
  const manifest = await read(manifestPath, "utf8")
  const prepared = releaseSubject.exec(git("log", "-1", "--format=%s"))
  let version, notes
  if (prepared) {
    version = prepared[1]
    notes = preparedNotes(changelog, manifest, version)
  } else {
    const tags = git("tag", "--merged", "HEAD", "--sort=-version:refname").split("\n")
    const tag = tags.find(value => releaseTag.test(value))
    const range = tag ? `${tag}..HEAD` : "HEAD"
    const records = git("log", "-z", "--format=%H%x00%B", range).split("\0")
    const changes = []
    for (let i = 0; i + 1 < records.length; i += 2) {
      const change = classify(records[i + 1].trim())
      if (change) changes.push({ ...change, sha: records[i] })
    }
    if (!changes.length) return false
    version = nextVersion(tag?.slice(1), Math.max(...changes.map(change => change.rank)))
    const changesMarkdown = releaseNotes(changes, repository)
    if (!changelog.startsWith("# Changelog") || findEntries(changelog, version).length) {
      throw new Error("Invalid changelog or existing release entry")
    }
    const updated = updateVersion(manifest, version)
    const readmePath = join(cwd, "README.md")
    const readme = await read(readmePath, "utf8")
    if ([...readme.matchAll(readmeVersion)].length !== 1) {
      throw new Error("README.md must have exactly one release version label")
    }
    const updatedReadme = readme.replace(readmeVersion, `<strong>Version ${version}</strong>`)
    const date = new Date().toISOString().slice(0, 10)
    const title = tag
      ? `[${version}](https://github.com/${repository}/compare/${tag}...v${version})`
      : version
    notes = `## ${title} (${date})\n\n${changesMarkdown}`
    const history = changelog.slice("# Changelog".length).trimStart()
    await write(changelogPath, `# Changelog\n\n${notes}\n${history ? `\n${history}` : ""}`)
    if (manifest !== updated) await write(manifestPath, updated)
    if (readme !== updatedReadme) await write(readmePath, updatedReadme)
    git("add", "--", "CHANGELOG.md", "pubspec.yaml", "README.md")
    git("commit", "-m", `chore(release): ${version}`)
  }

  const gitTag = `v${version}`
  const ref = `refs/tags/${gitTag}`
  const commit = git("rev-parse", "HEAD")
  const remoteCommit = remoteTagCommit(git, ref)
  if (remoteCommit) {
    if (remoteCommit !== commit || !prepared) {
      throw new Error(`${gitTag} already exists on origin`)
    }
  } else {
    if (!git("tag", "--list", gitTag)) git("tag", gitTag)
    if (git("rev-parse", `${ref}^{commit}`) !== commit) throw new Error(`${gitTag} points to another commit`)
    git("push", "--atomic", "origin", "HEAD:refs/heads/main", `${ref}:${ref}`)
  }
  const published = await publish({ version, gitTag, notes })
  return { version, gitTag, published, commit }
}

function isNewerTag(tag, latestTag) {
  const version = releaseTag.exec(tag)?.[1]
  const latestVersion = releaseTag.exec(latestTag)?.[1]
  if (!version || !latestVersion) return false
  const parts = version.split(".").map(BigInt)
  const latestParts = latestVersion.split(".").map(BigInt)
  const firstDifference = parts.findIndex((part, index) => part !== latestParts[index])
  return firstDifference !== -1 && parts[firstDifference] > latestParts[firstDifference]
}

export async function formatGitHubNotes(notes, repository, findPullRequest) {
  const [heading, ...lines] = notes.trim().split(/\r?\n/)
  const match = /^## (?:\[v?\d+\.\d+\.\d+\]\((https:\/\/github\.com\/[^ )]+\/compare\/v[\d.]+\.\.\.v[\d.]+)\)|v?\d+\.\d+\.\d+) \(\d{4}-\d{2}-\d{2}\)$/.exec(heading)
  if (!match) return notes
  const base = `https://github.com/${repository}`
  const cache = new Map()
  const formatted = []
  for (const line of lines) {
    const sha = /\/commit\/([a-f0-9]{40})\)/.exec(line)?.[1]
    if (!sha || !line.startsWith("* ") || !line.includes(`${base}/commit/${sha}`) || /\bby @/.test(line)) {
      formatted.push(line)
      continue
    }
    if (!cache.has(sha)) cache.set(sha, await findPullRequest(sha))
    const pr = cache.get(sha)
    if (!pr || !/^[\w-]+(?:\[bot\])?$/.test(pr.user?.login ?? "") || !Number.isSafeInteger(pr.number) || pr.number <= 0) {
      formatted.push(line)
      continue
    }
    const link = `[#${pr.number}](${base}/pull/${pr.number})`
    const suffix = ` (#${pr.number})`
    const entry = line.replace(`${suffix} ([`, " ([")
    formatted.push(`${entry}${entry.includes(link) ? "" : ` in ${link}`} by @${pr.user.login}`)
  }
  const body = formatted.join("\n").trim()
  return match[1]?.startsWith(`${base}/compare/`)
    ? `${body}\n\n**Full Changelog**: ${match[1]}`
    : body
}

export async function publishGitHub({ repository, token, gitTag, notes, recovery, request = fetch }) {
  if (!/^[\w.-]+\/[\w.-]+$/.test(repository ?? "") || !token) throw new Error("Expected GITHUB_REPOSITORY and GH_TOKEN")
  const url = `https://api.github.com/repos/${repository}/releases`
  const headers = { Authorization: `Bearer ${token}`, Accept: "application/vnd.github+json", "Content-Type": "application/json" }
  const options = { headers, redirect: "error", signal: AbortSignal.timeout(30_000) }
  const existing = await request(`${url}/tags/${encodeURIComponent(gitTag)}`, options)
  if (existing.ok) return (await existing.json()).html_url
  if (existing.status !== 404) throw new Error(`GitHub release lookup failed: HTTP ${existing.status}`)
  const formatted = await formatGitHubNotes(notes, repository, async sha => {
    try {
      const response = await request(`https://api.github.com/repos/${repository}/commits/${sha}/pulls`, options)
      if (!response.ok) throw new Error(`HTTP ${response.status}`)
      return (await response.json()).find(pr => pr.merged_at && pr.base?.ref === "main" &&
        pr.base.repo?.full_name?.toLowerCase() === repository.toLowerCase())
    } catch (error) {
      console.warn(`Could not look up pull requests for ${sha}: ${error.message}`)
      return undefined
    }
  })
  const body = { tag_name: gitTag, name: gitTag, body: formatted, draft: false, prerelease: false }
  if (recovery) {
    const latest = await request(`${url}/latest`, options)
    if (!latest.ok && latest.status !== 404) {
      throw new Error(`GitHub latest release lookup failed: HTTP ${latest.status}`)
    }
    body.make_latest = String(latest.status === 404 || isNewerTag(gitTag, (await latest.json()).tag_name))
  }
  const response = await request(url, { ...options, method: "POST", body: JSON.stringify(body) })
  if (!response.ok) throw new Error(`GitHub release creation failed: HTTP ${response.status}`)
  return (await response.json()).html_url
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const { CI_SHA, GITHUB_REPOSITORY, GH_TOKEN, GITHUB_OUTPUT } = process.env
  const args = process.argv.slice(2)
  if (args.length && (args.length !== 2 || args[0] !== "--recover" || !releaseTag.test(args[1]))) {
    throw new Error("Expected no arguments or --recover vX.Y.Z")
  }
  if (!/^[a-f0-9]{40}$/.test(CI_SHA ?? "") || !GH_TOKEN || !GITHUB_REPOSITORY) {
    throw new Error("Expected a verified main SHA and workflow token")
  }
  const name = "github-actions[bot]"
  const email = "41898282+github-actions[bot]@users.noreply.github.com"
  const result = await runRelease({
    cwd: fileURLToPath(new URL("../../", import.meta.url)),
    env: { ...process.env, GIT_AUTHOR_NAME: name, GIT_AUTHOR_EMAIL: email, GIT_COMMITTER_NAME: name, GIT_COMMITTER_EMAIL: email },
    identity: `${name} <${email}>`,
    expectedHead: CI_SHA,
    repository: GITHUB_REPOSITORY,
    recoveryTag: args[1],
    publish: release => publishGitHub({ ...release, repository: GITHUB_REPOSITORY, token: GH_TOKEN })
  })
  if (result && GITHUB_OUTPUT) {
    const { gitTag, commit } = result
    if (!releaseTag.test(gitTag) || !/^[a-f0-9]{40}$/.test(commit)) {
      throw new Error("Invalid release tag or checkout SHA")
    }
    await appendFile(GITHUB_OUTPUT, `tag=${gitTag}\ncommit=${commit}\n`)
  }
  console.log(result ? `Release ${result.gitTag}: ${result.published}` : "Superseded CI run or no release-worthy commits")
}
