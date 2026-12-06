import { execFileSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import semanticRelease from "semantic-release"
import { releaseConfig } from "./config.mjs"

const cwd = fileURLToPath(new URL("../../", import.meta.url))
const email = process.env.RELEASE_GIT_EMAIL?.trim()

if (!email) {
  throw new Error("Set RELEASE_GIT_EMAIL to the verified Git email for abdukabirov")
}

const identity = `abdukabirov <${email}>`
const env = {
  ...process.env,
  GIT_AUTHOR_NAME: "abdukabirov",
  GIT_AUTHOR_EMAIL: email,
  GIT_COMMITTER_NAME: "abdukabirov",
  GIT_COMMITTER_EMAIL: email
}

for (const role of ["AUTHOR", "COMMITTER"]) {
  const resolved = execFileSync("git", ["var", `GIT_${role}_IDENT`], { cwd, env, encoding: "utf8" })
  if (!resolved.startsWith(`${identity} `)) {
    throw new Error(`Git ${role.toLowerCase()} identity could not be verified`)
  }
}

await semanticRelease(releaseConfig, { cwd, env })
