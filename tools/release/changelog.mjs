import { execFileSync } from "node:child_process"
import { readFile } from "node:fs/promises"
import { resolve } from "node:path"
import changelog from "@semantic-release/changelog"

export const verifyConditions = changelog.verifyConditions

export async function prepare(options, context) {
  const { cwd, env, nextRelease, logger } = context
  const file = options.changelogFile
  const current = await readFile(resolve(cwd, file), "utf8").catch((error) => {
    if (error.code === "ENOENT") return ""
    throw error
  })
  const latestVersion = current.match(/^## \[?(\d+\.\d+\.\d+)(?=\]|\s|$)/m)?.[1]

  if (latestVersion !== nextRelease.version) {
    await changelog.prepare(options, context)
    return
  }

  const releaseCommit = execFileSync("git", ["log", "-1", "--format=%H", "--", file], {
    cwd,
    env,
    encoding: "utf8"
  }).trim()
  if (releaseCommit !== nextRelease.gitHead) {
    throw new Error(`${nextRelease.gitTag} is already prepared at ${releaseCommit}. Complete that release before publishing from the newer commit.`)
  }

  logger.log("Keeping the existing changelog entry for %s", nextRelease.gitTag)
}
