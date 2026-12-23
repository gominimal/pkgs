// The config schemas, built with the zod major version package.json overrides:
// nested defaults are filled in, and editor options carry only what was set.
import assert from 'node:assert/strict'
import { createRequire } from 'node:module'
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

console.log('bash-language-server: config checks passed')
