import { readFile, writeFile } from "node:fs/promises"
import { join } from "node:path"

const stableVersion = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/

export function updateVersion(manifest, nextVersion) {
  const declarations = [...manifest.matchAll(/^version\s*:[^\r\n]*/gm)]
  const current = declarations.length === 1
    ? /^(version[ \t]*:[ \t]*)(\d+\.\d+\.\d+)\+([1-9]\d*)([ \t]*(?:#[^\r\n]*)?)$/.exec(declarations[0][0])
    : null

  if (!current || !stableVersion.test(current[2]) || !stableVersion.test(nextVersion)) {
    throw new Error("Expected one pubspec.yaml version in MAJOR.MINOR.PATCH+BUILD format and a stable release version")
  }

  const [, prefix, version, build, suffix] = current
  const nextBuild = version === nextVersion ? build : String(BigInt(build) + 1n)
  return manifest.replace(current[0], () => `${prefix}${nextVersion}+${nextBuild}${suffix}`)
}

export async function prepare(_options, { cwd, nextRelease }) {
  const manifestPath = join(cwd, "pubspec.yaml")
  const manifest = await readFile(manifestPath, "utf8")
  const updated = updateVersion(manifest, nextRelease.version)
  if (updated !== manifest) {
    await writeFile(manifestPath, updated)
  }
}
