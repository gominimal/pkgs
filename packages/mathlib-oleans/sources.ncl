# The nine sha256-pinned sources of Mathlib v4.36.0: Mathlib itself and the
# Lake packages its lake-manifest.json pins. ONE definition, imported by both
# mathlib-oleans (which compiles them) and mathlib (which installs their
# licences and checks the ProofWidgets widget bundles its notices cover), so
# the two cannot drift.
#
# The dependency pins are Mathlib v4.36.0's own lake-manifest.json. The
# tarballs sit under aeneas-latest/ in staging only because that package
# mirrored the same pins first (Aeneas requires this Mathlib tag).
let { Source, .. } = import "minimal.ncl" in
[
  {
    url = "gs://minimal-staging-archives/aeneas-latest/mathlib-fc4f59e.tar.gz",
    sha256 = "d2a51957e3193e2014c698d0f88e45f5c7ebf8968814309c0118722ed33c18ab",
    extract = true,
  } | Source,
  # leanprover-community/plausible @ 054b228ce0ac61d767c6e71ba73a24728f191b72 (Mathlib lake-manifest.json)
  {
    url = "gs://minimal-staging-archives/aeneas-latest/plausible-054b228.tar.gz",
    sha256 = "cdafaed204c7715bb8410b80f2e56650798a407399451bfbb98036551a350e92",
    extract = true,
  } | Source,
  # leanprover-community/LeanSearchClient @ 4fb58e749ef3fc0395fe274f6cab70c2ea85f1c9
  {
    url = "gs://minimal-staging-archives/aeneas-latest/LeanSearchClient-4fb58e7.tar.gz",
    sha256 = "b15298df69660a9bb620b2cfa7d713e1d5ac9d34b032f354f9d9bf3cd8986a2c",
    extract = true,
  } | Source,
  # leanprover-community/import-graph @ 8370c640afcd1cc3fb1cb9bf1560cc66eafee5e0
  {
    url = "gs://minimal-staging-archives/aeneas-latest/importGraph-8370c64.tar.gz",
    sha256 = "037f6314f8ca5bbac15528368ed130514ab6a16a47fccd03525a9a31134ab87f",
    extract = true,
  } | Source,
  # leanprover-community/ProofWidgets4 @ 2f0f3520daeac2d9310ff25b7a877a0e5cdaa203
  {
    url = "gs://minimal-staging-archives/aeneas-latest/proofwidgets-2f0f352.tar.gz",
    sha256 = "d09a4398fa7fe7c5110781daa96e01c9f7d2a743e2516e1d7dade49192a2d6ee",
    extract = true,
  } | Source,
  # leanprover-community/aesop @ 66ff77cf0c4c898799e4b94d14db55f7a02d0c5a
  {
    url = "gs://minimal-staging-archives/aeneas-latest/aesop-66ff77c.tar.gz",
    sha256 = "51db3ab22a9b77b396d40f406dadce6da54824aeb53fb296fb9fe2bee24b4a83",
    extract = true,
  } | Source,
  # leanprover-community/quote4 @ ff055a2fcc835935e0ae607339b455a5f5896b4b
  {
    url = "gs://minimal-staging-archives/aeneas-latest/Qq-ff055a2.tar.gz",
    sha256 = "1b46cbdb905c4899d3cafa078efd8b6c7560e6f73f6eee6cfa071275010872df",
    extract = true,
  } | Source,
  # leanprover-community/batteries @ b4b25a3886a16daacaf6615c2eea7170a6e8f458
  {
    url = "gs://minimal-staging-archives/aeneas-latest/batteries-b4b25a3.tar.gz",
    sha256 = "fc36428a1062ae5d2f380359a64aa6384a973b2ec840db8e36794bfbdb7e8b2a",
    extract = true,
  } | Source,
  # leanprover/lean4-cli @ 50810f72af7618bee62fe9800dc26e806c188703
  {
    url = "gs://minimal-staging-archives/aeneas-latest/Cli-50810f7.tar.gz",
    sha256 = "da44e9be5f969c68d31df9738b397fe73e76e6ee15dc7bf873d3d1680f7520de",
    extract = true,
  } | Source,
]
