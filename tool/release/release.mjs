import { execFileSync } from "node:child_process"
import { readFile, writeFile } from "node:fs/promises"
import { join, resolve } from "node:path"
import { fileURLToPath } from "node:url"
import { updateVersion } from "./flutter-version.mjs"

const stable = "(?:0|[1-9][0-9]*)"
const versionPattern = `${stable}\\.${stable}\\.${stable}`
const releaseSubject = new RegExp(`^chore\\(release\\): (${versionPattern})(?: \\[skip ci\\])?$`)

export function classify(message) {
  const [subject, ...body] = message.split(/\r?\n/)
  const match = /^([a-z]+)(?:\([^()\r\n]+\))?(!)?: (\S.*)$/.exec(subject)
  if (!match) return null
  const [, type, breaking, description] = match
  const footer = body.join("\n").split(/\n\n/).at(-1)
  if (breaking || (body[0] === "" && /^BREAKING(?: CHANGE|-CHANGE): \S/m.test(footer))) {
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

  const changelogPath = join(cwd, "CHANGELOG.md")
  const manifestPath = join(cwd, "pubspec.yaml")
  const changelog = (await read(changelogPath, "utf8")).replaceAll("\r\n", "\n")
  const manifest = await read(manifestPath, "utf8")
  const entries = changelog.split(/^## /m).slice(1)
  const findEntry = version => entries.find(entry =>
    entry.startsWith(`${version} (`) || entry.startsWith(`[${version}](`) ||
    entry.startsWith(`[${version}] - `))
  const prepared = releaseSubject.exec(git("log", "-1", "--format=%s"))
  if (recoveryTag !== undefined && (!prepared || recoveryTag !== `v${prepared[1]}`)) {
    throw new Error("Recovery tag must match the prepared release at the tip of main")
  }
  let version, notes
  if (prepared) {
    version = prepared[1]
    const entry = findEntry(version)
    if (!entry || updateVersion(manifest, version) !== manifest) throw new Error("Prepared release files do not match the release commit")
    notes = `## ${entry.trimEnd()}`
  } else {
    const tags = git("tag", "--merged", "HEAD", "--sort=-version:refname").split("\n")
    const tag = tags.find(value => new RegExp(`^v${versionPattern}$`).test(value))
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
    if (!changelog.startsWith("# Changelog") || findEntry(version)) {
      throw new Error("Invalid changelog or existing release entry")
    }
    const updated = updateVersion(manifest, version)
    const date = new Date().toISOString().slice(0, 10)
    const title = tag
      ? `[${version}](https://github.com/${repository}/compare/${tag}...v${version})`
      : version
    notes = `## ${title} (${date})\n\n${changesMarkdown}`
    const history = changelog.slice("# Changelog".length).trimStart()
    await write(changelogPath, `# Changelog\n\n${notes}\n${history ? `\n${history}` : ""}`)
    if (manifest !== updated) await write(manifestPath, updated)
    git("add", "--", "CHANGELOG.md", "pubspec.yaml")
    git("commit", "-m", `chore(release): ${version}`)
  }

  const gitTag = `v${version}`
  const ref = `refs/tags/${gitTag}`
  const commit = git("rev-parse", "HEAD")
  const remoteTag = git("ls-remote", "origin", ref, `${ref}^{}`)
  if (remoteTag) {
    const refs = new Map(remoteTag.split(/\r?\n/).map(line => line.split("\t").reverse()))
    if ((refs.get(`${ref}^{}`) ?? refs.get(ref)) !== commit || !prepared) {
      throw new Error(`${gitTag} already exists on origin`)
    }
  } else {
    if (recoveryTag !== undefined) throw new Error("Recovery requires an existing remote tag")
    if (!git("tag", "--list", gitTag)) git("tag", gitTag)
    if (git("rev-parse", `${ref}^{commit}`) !== commit) throw new Error(`${gitTag} points to another commit`)
    git("push", "--atomic", "origin", "HEAD:refs/heads/main", `${ref}:${ref}`)
  }
  const published = await publish({ version, gitTag, notes })
  return { version, gitTag, published }
}

export async function publishGitHub({ repository, token, gitTag, notes, request = fetch }) {
  if (!/^[\w.-]+\/[\w.-]+$/.test(repository ?? "") || !token) throw new Error("Expected GITHUB_REPOSITORY and GH_TOKEN")
  const url = `https://api.github.com/repos/${repository}/releases`
  const headers = { Authorization: `Bearer ${token}`, Accept: "application/vnd.github+json", "Content-Type": "application/json" }
  const options = { headers, redirect: "error", signal: AbortSignal.timeout(30_000) }
  const existing = await request(`${url}/tags/${encodeURIComponent(gitTag)}`, options)
  if (existing.ok) return (await existing.json()).html_url
  if (existing.status !== 404) throw new Error(`GitHub release lookup failed: HTTP ${existing.status}`)
  const response = await request(url, {
    ...options,
    method: "POST",
    body: JSON.stringify({ tag_name: gitTag, name: gitTag, body: notes, draft: false, prerelease: false })
  })
  if (!response.ok) throw new Error(`GitHub release creation failed: HTTP ${response.status}`)
  return (await response.json()).html_url
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const { CI_SHA, GITHUB_REPOSITORY, GH_TOKEN } = process.env
  const args = process.argv.slice(2)
  if (args.length && (args.length !== 2 || args[0] !== "--recover" || !new RegExp(`^v${versionPattern}$`).test(args[1]))) {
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
  console.log(result ? `Release ${result.gitTag}: ${result.published}` : "Superseded CI run or no release-worthy commits")
}
