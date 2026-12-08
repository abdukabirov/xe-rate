import { execFileSync } from "node:child_process"
import { createHash } from "node:crypto"
import { existsSync, mkdtempSync, readdirSync, rmSync, rmdirSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join, resolve } from "node:path"

const [input, output, ...extra] = process.argv.slice(2)
const {
  ANDROID_HOME,
  JAVA_HOME,
  XE_RATE_ANDROID_KEYSTORE_BASE64: base64,
  XE_RATE_ANDROID_KEYSTORE_PASSWORD: password,
  ...childEnv
} = process.env

if (!input || !output || extra.length || !existsSync(input) || existsSync(output)) {
  throw new Error("Expected an input APK and a new output path")
}
if (!ANDROID_HOME || !JAVA_HOME || !base64?.trim() || !password) {
  throw new Error("Android SDK, Java and both signing secrets are required")
}
const source = resolve(input)
const signed = resolve(output)
const buildTools = join(ANDROID_HOME, "build-tools")
const signer = readdirSync(buildTools)
  .filter(version => /^\d+\.\d+\.\d+$/.test(version))
  .sort((a, b) => a.localeCompare(b, "en", { numeric: true }))
  .map(version => join(buildTools, version, "lib", "apksigner.jar"))
  .findLast(path => existsSync(path))
if (!signer) throw new Error("apksigner.jar is missing from the Android SDK")

const bin = name => join(JAVA_HOME, "bin", process.platform === "win32" ? name + ".exe" : name)
const temp = mkdtempSync(join(tmpdir(), "xe-rate-signing-"))
const keystore = join(temp, "xe-rate.p12")
const passwordVariable = "XE_RATE_APKSIGNER_PASSWORD"
const signingEnv = { ...childEnv, [passwordVariable]: password }
const signingAlias = "xe-rate"
const run = (label, command, args, env = childEnv) => {
  try {
    return execFileSync(command, args, { env, stdio: ["ignore", "pipe", "pipe"] })
  } catch {
    throw new Error(label)
  }
}

try {
  writeFileSync(keystore, Buffer.from(base64.trim(), "base64"), { mode: 0o600 })
  const certificate = run("Could not read the Android signing certificate", bin("keytool"), [
    "-exportcert", "-storetype", "PKCS12", "-keystore", keystore, "-alias", signingAlias,
    "-storepass:env", passwordVariable
  ], signingEnv)
  run("Could not sign the Android APK", bin("java"), [
    "-jar", signer, "sign", "--ks", keystore, "--ks-key-alias", signingAlias,
    "--ks-pass", "env:" + passwordVariable, "--key-pass", "env:" + passwordVariable,
    "--out", signed, source
  ], signingEnv)
  const report = run("Could not verify the signed Android APK", bin("java"), [
    "-jar", signer, "verify", "--verbose", "--print-certs", signed
  ]).toString("utf8")
  const fingerprint = createHash("sha256").update(certificate).digest("hex")
  const signers = [...report.matchAll(/certificate SHA-256 digest: ([a-f0-9]{64})/gi)]
  if (!/^Number of signers: 1\r?$/m.test(report) ||
      signers.length === 0 ||
      signers.some(([, digest]) => digest.toLowerCase() !== fingerprint)) {
    throw new Error("Android APK signature does not match the release key")
  }
  console.log("Android APK signature verified")
} finally {
  rmSync(keystore, { force: true })
  rmdirSync(temp)
}
