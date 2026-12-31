// The config schemas, built with the zod major version package.json overrides:
// nested defaults are filled in, and editor options carry only what was set.
import assert from 'node:assert/strict'
import fs from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const require = createRequire(join(process.argv[2], 'package.json'))
const config = require('bash-language-server/out/config.js')

const defaults = config.getDefaultConfiguration()
assert.equal(defaults.shellcheckPath, 'shellcheck')
assert.equal(defaults.shfmt.path, 'shfmt')
assert.equal(defaults.shfmt.languageDialect, 'auto')

const options = v => config.InitializationOptionsSchema.parse(v)
assert.deepEqual(options({}), {})
assert.deepEqual(options({ shfmt: { caseIndent: true } }), { shfmt: { caseIndent: true } })
assert.deepEqual(options({ shellcheckArguments: '-x  -a' }), { shellcheckArguments: ['-x', '-a'] })
assert.equal(config.InitializationOptionsSchema.safeParse({ logLevel: 'nope' }).success, false)

// .editorconfig globs, matched by the minimatch major version package.json overrides.
const editorconfig = require('editorconfig')
const root = fs.mkdtempSync(join(tmpdir(), 'bls-check-'))
fs.writeFileSync(join(root, '.editorconfig'),
  'root = true\n[*.{sh,bash}]\nindent_size = 3\n[lib/**.sh]\nindent_size = 5\n')
const size = f => editorconfig.parseSync(join(root, f)).indent_size
assert.equal(size('a.sh'), 3)
assert.equal(size('sub/a.bash'), 3)
assert.equal(size('lib/deep/a.sh'), 5)
assert.equal(size('a.txt'), undefined)
fs.rmSync(root, { recursive: true })

console.log('bash-language-server: config checks passed')
