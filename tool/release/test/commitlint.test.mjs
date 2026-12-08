import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { test } from "node:test"
import { fileURLToPath } from "node:url"

const cwd = fileURLToPath(new URL("../", import.meta.url))

function lint(message) {
  const cli = fileURLToPath(new URL("../node_modules/@commitlint/cli/cli.js", import.meta.url))
  const result = spawnSync(process.execPath, [cli], {
      cwd,
      input: `${message}\n`,
      stdio: ["pipe", "pipe", "pipe"]
  })
  if (result.error) throw result.error
  assert.ok([0, 1].includes(result.status), result.stderr.toString())
  return result.status === 0
}

test("accepts approved Conventional Commit examples", () => {
  for (const message of [
    "feat(currency): add a currency",
    "fix(exchange): correct rounding",
    "perf(crypto): reduce image rebuilds",
    "build(android): update Gradle",
    "ci: validate pull request titles",
    "docs: update setup instructions",
    "test: cover retry behavior",
    "refactor(api): simplify parsing",
    "style: format Dart sources",
    "chore: refresh tooling",
    "revert: revert the previous change",
    "feat(exchange)!: change saved amounts",
    "fix(api): change the response\n\nBREAKING CHANGE: remove the old response field"
  ]) {
    assert.equal(lint(message), true, message)
  }
})

test("rejects unapproved types and WIP subjects", () => {
  for (const message of [
    "wip: unfinished work",
    "WIP: unfinished work",
    "unknown: unsupported change",
    "feat: WIP unfinished work",
    "fixup! fix: correct rounding",
    "squash! feat: add a currency",
    "feat(exchange)!!: change saved amounts"
  ]) {
    assert.equal(lint(message), false, message)
  }
})
