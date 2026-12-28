// Packs and unpacks a small package with lerna's own code and with pacote's:
// both use tar, whose major version package.json overrides.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import fs from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

const prefix = process.argv[2]
const require = createRequire(join(prefix, 'package.json'))
const pacote = require('pacote')
const Arborist = require('@npmcli/arborist')

const tmp = fs.mkdtempSync(join(tmpdir(), 'lerna-check-'))
const src = join(tmp, 'src')
const manifest = {
  name: 'demo',
  version: '1.2.3',
  bin: { demo: 'cli.js' },
  files: ['lib/**/*.js', '!lib/**/*.test.js', 'x{1,2}.txt'],
}
const files = {
  'package.json': JSON.stringify(manifest),
  'cli.js': '#!/usr/bin/env node\n',
  'lib/deep/a.js': 'a',
  'lib/deep/a.test.js': 'left out',
  'x1.txt': 'x1',
  'x3.txt': 'left out',
}
for (const [name, text] of Object.entries(files)) {
  fs.mkdirSync(join(src, name, '..'), { recursive: true })
  fs.writeFileSync(join(src, name), text, { mode: 0o644 })
}
const packed = ['cli.js', 'lib/deep/a.js', 'package.json', 'x1.txt']

const opts = { cache: join(tmp, 'cache'), Arborist }
// `rewritten`: package.json was packed from a changed copy, so only its fields
// are compared. Every other file must come back byte for byte.
const unpack = async (tgz, name, { rewritten = false } = {}) => {
  const dest = join(tmp, name)
  await pacote.extract(`file:${tgz}`, dest, opts)
  const got = fs.readdirSync(dest, { recursive: true })
    .filter(f => fs.lstatSync(join(dest, f)).isFile()).sort()
  assert.deepEqual(got, packed)
  for (const f of got) {
    const text = fs.readFileSync(join(dest, f), 'utf8')
    if (rewritten && f === 'package.json') assert.deepEqual(JSON.parse(text), JSON.parse(files[f]), f)
    else assert.equal(text, files[f], f)
  }
  assert.ok(fs.statSync(join(dest, 'cli.js')).mode & 0o100, 'the bin is executable')
}

// pacote
const tgz = join(tmp, 'pacote.tgz')
fs.writeFileSync(tgz, await pacote.tarball(`file:${src}`, opts))
await unpack(tgz, 'from-pacote')

// pacote leaves patchedDependencies out of the packed package.json, and changes
// nothing else.
fs.writeFileSync(join(src, 'package.json'),
  JSON.stringify({ ...manifest, patchedDependencies: { 'dep@1.0.0': 'dep.patch' } }))
const stripped = join(tmp, 'stripped.tgz')
fs.writeFileSync(stripped, await pacote.tarball(`file:${src}`, { ...opts, cache: join(tmp, 'cache3') }))
await unpack(stripped, 'from-pacote-stripped', { rewritten: true })
fs.writeFileSync(join(src, 'package.json'), files['package.json'])

// lerna publish
const dist = join(prefix, 'node_modules/lerna/dist')
const chunk = fs.readdirSync(dist).find(f => /^chunk-.*\.js$/.test(f) &&
  fs.readFileSync(join(dist, f), 'utf8').includes('async function packDirectory('))
assert.ok(chunk, 'lerna has no packDirectory')
const { packDirectory } = await import(pathToFileURL(join(dist, chunk)))
const out = await packDirectory(manifest, src, { ignorePrepublish: true })
assert.deepEqual(out.files.map(f => f.path).sort(), packed)
await unpack(out.tarFilePath, 'from-lerna')

// A tarball that fails its integrity check leaves nothing behind.
const bad = join(tmp, 'bad')
const integrity = `sha512-${createHash('sha512').update('other').digest('base64')}`
await assert.rejects(
  pacote.extract(`file:${tgz}`, bad, { ...opts, cache: join(tmp, 'cache2'), integrity }),
  { code: 'EINTEGRITY' })
assert.deepEqual(fs.readdirSync(bad), [])

fs.rmSync(tmp, { recursive: true })
console.log('lerna: archive checks passed')
