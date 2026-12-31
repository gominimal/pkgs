# The amaro (node's built-in TypeScript type stripper) each node line bundles, as ONE value.
#
# node and node-lts read their own entry in `bundled` (their build.sh fails unless
# deps/amaro/package.json is that version), and amaro-wasm builds the swc wasm for every
# distinct version listed there, from that version's tag tarball pinned in `tag_sha256`. So a
# node bump that moves its bundled amaro edits this file and the sha256 of the shipped wasm
# module (`AMARO_SHIPPED` in that node's build.sh), and amaro-wasm rebuilds with it in the same
# change. The module is in lib/wasm.js and dist/internal.js for amaro 1.3+ (node), and in
# dist/index.js up to 1.2 (node-lts). pkgmgr's updater rewrites the entry and pins the new tag
# tarball; it re-derives `AMARO_SHIPPED` for the dist/index.js layout only, so for 1.3+ check
# it by hand.
{
  bundled = {
    node = "1.3.0",
    node-lts = "1.1.11",
  },
  # https://github.com/nodejs/amaro/archive/refs/tags/v<version>.tar.gz, one per version
  # `bundled` names (an unlisted one fails evaluation).
  tag_sha256 = {
    "1.1.11" = "f65b4e8ae9ab519e8db1824377eb621d7fce66e21ae1020621d8f54b6ed774fa",
    "1.3.0" = "7023bf389957c7c07482ff1ca50dd969c4b5792331079d61a82c5eabc09d3317",
  },
}
