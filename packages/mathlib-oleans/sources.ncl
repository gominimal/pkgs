# The nine sha256-pinned sources of Mathlib v4.37.1: Mathlib itself and the
# Lake packages its lake-manifest.json pins. ONE definition, imported by both
# mathlib-oleans (which compiles them) and mathlib (which installs their
# licences and checks the ProofWidgets widget bundles its notices cover), so
# the two cannot drift.
#
# The dependency pins are Mathlib v4.37.1's own lake-manifest.json. The
# tarballs sit under aeneas-latest/ in staging only because that package
# mirrored the same pins first (it builds against this Mathlib tag).
let { Source, .. } = import "minimal.ncl" in
[
  {
    url = "gs://minimal-staging-archives/aeneas-latest/mathlib-58f6e1a.tar.gz",
    sha256 = "6664dbf7a8a032a0675f45697f003afcf652b7e2003241c52bc2501ddfe41e85",
    extract = true,
  } | Source,
  # leanprover-community/plausible @ a8bf4891aaf66ddc65658bd750547a9bf92d24e9 (Mathlib lake-manifest.json)
  {
    url = "gs://minimal-staging-archives/aeneas-latest/plausible-a8bf489.tar.gz",
    sha256 = "629238f2541da88c5c6fa67ea0dbb947b8b9c9f1bf57ce0ba37d63e312ec371b",
    extract = true,
  } | Source,
  # leanprover-community/LeanSearchClient @ bb1df0f7eae8bd95584b37b5f6bd33c6440d2e3c
  {
    url = "gs://minimal-staging-archives/aeneas-latest/LeanSearchClient-bb1df0f.tar.gz",
    sha256 = "f220e573decce1ad9ae2d6ac8f4d29622078eb17a9f654bb0ce92367763fc078",
    extract = true,
  } | Source,
  # leanprover-community/import-graph @ f0ec96a5dd1e6b3bc30b24b8d4a8654f44400fb4
  {
    url = "gs://minimal-staging-archives/aeneas-latest/importGraph-f0ec96a.tar.gz",
    sha256 = "5986ed67adfc3f48750970dab1fece2a419cd8e460cc474795ea6a42c29347ca",
    extract = true,
  } | Source,
  # leanprover-community/ProofWidgets4 @ b73b2425e20b658d63cd5ae2ed30be6348834470
  {
    url = "gs://minimal-staging-archives/aeneas-latest/proofwidgets-b73b242.tar.gz",
    sha256 = "a40f17cc982c4cea56d11a700a1e9c60906e656a4983c7bc04387f96bf38afd2",
    extract = true,
  } | Source,
  # leanprover-community/aesop @ ca855b22e68cfea2e5c1c10cc7df40ed293e1cc2
  {
    url = "gs://minimal-staging-archives/aeneas-latest/aesop-ca855b2.tar.gz",
    sha256 = "2e70b6e4e76b2171b7f110d22433c6df90211ca4545fde1e2c6cc21322f98efd",
    extract = true,
  } | Source,
  # leanprover-community/quote4 @ 18f91fdfbd847b5caa9f53cab0431d61a070bb7e
  {
    url = "gs://minimal-staging-archives/aeneas-latest/Qq-18f91fd.tar.gz",
    sha256 = "beda9fa28ab6b3ee64a9d6425907d7c9f6d9ad1727f61397871ec4b2dee2ac82",
    extract = true,
  } | Source,
  # leanprover-community/batteries @ 18769424d1fbdc9c879be31a1c59d2f3aa5622b1
  {
    url = "gs://minimal-staging-archives/aeneas-latest/batteries-1876942.tar.gz",
    sha256 = "c4c8598952ad233aa7987c83073332e81dd6f220c32a3c86a390414f89d410b0",
    extract = true,
  } | Source,
  # leanprover/lean4-cli @ 34f029c3662d55f9d83b8231c636030769aaa555
  {
    url = "gs://minimal-staging-archives/aeneas-latest/Cli-34f029c.tar.gz",
    sha256 = "796eecba11ba368e3cb5e02b08fc10bc5a5e0d91833efc9c3ebc8555b0c3baa5",
    extract = true,
  } | Source,
]
