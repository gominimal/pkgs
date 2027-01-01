let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let { target, .. } = import "config.ncl" in
let base = import "../base/build.ncl" in
let e2fsprogs = import "../e2fsprogs/build.ncl" in

# Pinned upstream Alpine release the guest userland is assembled from.
#
# Fetched from the staging mirror, not dl-cdn.alpinelinux.org: a branch's
# /main/ directory only ever holds each package's *current* build, so the
# moment Alpine rebuilds one of these (bash-5.3.9-r1 -> -r2) the pinned
# filename 404s. Upstream paths map onto the mirror one-to-one —
# https://dl-cdn.alpinelinux.org/alpine/<branch>/... is mirrored at
# gs://minimal-staging-archives/alpine/<branch>/... — so the source of every
# object below is its own key.
#
# To bump: raise both versions, re-resolve the whole closure against the new
# branch's APKINDEX (it is version-locked to that branch, so it moves as a
# unit, not package by package), mirror the new objects, then refresh every
# sha256 below.
let alpine_branch = "v3.24" in
let alpine_release = "3.24.4" in

let alpine_arch =
  match {
    { arch = 'Arm64, .. } => "aarch64",
    { arch = 'Amd64, .. } => "x86_64",
  } target
in

# One pinned Alpine binary package. The version is the same on both arches but
# the artifact is not, so each entry records both digests and the build target
# picks one.
let apk = fun pkg arm64_sha256 amd64_sha256 =>
  {
    url = "gs://minimal-staging-archives/alpine/%{alpine_branch}/main/%{alpine_arch}/%{pkg}.apk",
    sha256 = (
      match {
        { arch = 'Arm64, .. } => arm64_sha256,
        { arch = 'Amd64, .. } => amd64_sha256,
      } target
    ),
  } | Source
in
{
  name = "microvm-rootfs",

  # A read-only ext4 guest userland for a libkrun microVM, assembled entirely
  # from pinned upstream Alpine artifacts: the minirootfs tarball (musl libc +
  # busybox + baselayout) overlaid with a sha256-pinned closure of .apk files.
  # No package from this repo ends up in the image, so it carries no glibc —
  # that closure was the bulk of the previous ~180 MB image, against ~33 MB
  # here. See build.sh for the assembly, and for the sizing decision
  # https://github.com/gominimal/pkgs/issues/531.
  #
  # The image is loaded as a virtio-blk block device (/dev/vda). The guest
  # minimald ships as the initramfs pid-1, mounts this image, and chroots into
  # it — there is no standalone init in the image itself, and no minimald in it
  # either.
  #
  # Nothing here is a runtime_dep: runtime deps are hardlinked into the build
  # sandbox and would drag their glibc closures back in. Both entries below are
  # build-only — base gives build.sh bash/coreutils/tar/findutils, and
  # e2fsprogs gives mke2fs to pack the image.
  runtime_deps = [],
  build_deps = [
    { file = "build.sh" } | Local,
    base,
    e2fsprogs,

    # Alpine minirootfs: a complete rootfs tarball with musl, busybox (which
    # covers coreutils/grep/awk/sed and the ip, nsenter, fstrim and blkid
    # applets), and alpine-baselayout's /etc (passwd, group, hosts) plus the
    # /dev, /proc, /sys, /run, /tmp and /var/lib mountpoints.
    {
      url = "gs://minimal-staging-archives/alpine/%{alpine_branch}/releases/%{alpine_arch}/alpine-minirootfs-%{alpine_release}-%{alpine_arch}.tar.gz",
      sha256 = (
        match {
          { arch = 'Arm64, .. } => "4b14c18f7e90a063b61462ea1462a5732c154bf6adad594974fe6487cd98a8de",
          { arch = 'Amd64, .. } => "cdaa38cb8de3537967ee5b6c9b6cd00cc962da2b018e6eea48696bb274923012",
        } target
      ),
    } | Source,

    # Tools the guest needs that busybox does not provide, or provides only as
    # a partial applet. bash because the in-guest minimald chroots in and runs
    # /bin/bash; git because its session bring-up inits a minimal context that
    # shells out to git; e2fsprogs for mkfs.ext4, which the guest uses to format
    # the per-VM writable volume (/dev/vdb) on first boot; iproute2-minimal and
    # util-linux-misc for the real ip and nsenter (network/namespace plumbing —
    # busybox's applets are subsets); fstrim to reclaim space from /dev/vdb;
    # nftables for nft, which the guest minimald uses to load its host-address
    # classifier table (`socket cgroupv2` matches need NFT_SOCKET in the
    # virtio-linux kernel).
    apk
      "bash-5.3.9-r1"
      "95f4f976bdf2f4ca18ff41c32916eb6d7b12a0dae12504d55d04427460d6542f"
      "4ad962f26fb3c68365171233fe61e3c51bbee1cab35e8dc661198233daeab0dd",
    apk
      "e2fsprogs-1.47.4-r0"
      "52fd401e79ce6b0ff7648733ba4de3135083cd0132543534e72106e7ea767a00"
      "c7a99a18206827b09f0cfa2373e6f1db0963845ad8468a378a3b99a7e716a0e8",
    apk
      "fstrim-2.42.3-r1"
      "2a8f896aec5059e80c3e57bbb678d38470cdaaa6a0926ce631baf3bc70d7e92d"
      "2344b70dc160afdcbc3aaee5763e894b59b93b383daf9a75b40b461af814ecc5",
    apk
      "git-2.54.1-r0"
      "6a9dc5e00013a8daecedd1c2951ec16fc69f0e5ade6847db81e86a9e658323b7"
      "a8d6464152f823b28d80876142649bfddd8ac7959b5c24be9f8f7f2b5e2421dc",
    apk
      "iproute2-minimal-7.0.0-r0"
      "5ef23a7fd11df32dae739de6f3faca463711809eeab0391c38ad268636ee0b70"
      "7a40bb386c19e7945e09683402adf2e30b15ce0003267376aa758280ce96dc27",
    apk
      "nftables-1.1.6-r1"
      "e350dc0ae7667486f925a6719add6df562055799baf0e402077ef2b11839ac9e"
      "edca96e6160479bd734bb6cdb8412f84f689c6a771fdec75ce2c1c18f3e7cf42",
    apk
      "util-linux-misc-2.42.3-r1"
      "b04d1b39317348f03872bcafb5f5662d0e3f957b44469bef70a688c8a54a7e71"
      "8cba67c052d9932c61db6b32f3a6042b62cca642f16479ba066c59a5a97ffc55",

    # Shared-library closure of the seven packages above, resolved against the
    # v3.24 main APKINDEX. Alpine deps are recorded as sonames, so this is the
    # transitive set needed for them to load — nothing here is a direct guest
    # tool. It must be re-resolved as a unit on an Alpine bump.
    apk
      "brotli-libs-1.2.1-r0"
      "f802b9d5a329c216f02e73607cb8f662c434767e41686367ac0afcf6d0d45d64"
      "62a7e37e43bbfc1f8525a00ad2125fd5897135dc93b849733884cb78ffd8e26c",
    apk
      "c-ares-1.34.8-r0"
      "689603d300dc56f0b99e313506e4d7b3a3ffb87cec536324f8a306bc218afe67"
      "123fdeadc5ec884b897787f98d865492bf70402697b251cd1f3591a00b8c9d73",
    apk
      "e2fsprogs-libs-1.47.4-r0"
      "52124971ae397d599aadd79263fcd68fc9e271922ccf8185b124f35fe24c60c8"
      "2e067395a6981b06cfd2cd3abf0e6c6574f7ef64d02e01f75fc5323d4a337fb9",
    apk
      "gmp-6.3.0-r4"
      "4dab6e86b850fe1b5bc0cf2fac17efa4d7f648bea44f3d9019694cc1e1cb12b7"
      "85323ef5bce8ff234736dc2d6592ea37aebdc6348a531e27430bdfe38364d256",
    apk
      "jansson-2.15.0-r0"
      "a13822f5ca1772cced4bb7d3d178ec5dee770d8accba5b4816b2ddc413e6f055"
      "7681b41486e1f2b2efce11875c839533464ae8857d30fc49130f0039c6585fdb",
    apk
      "libblkid-2.42.3-r1"
      "9d0f24976c575c53c12526b6e078edf34c980c153bc8e5f1c1053cbece5b8cfa"
      "2512c2bff496ac2b8561a3c814d21d35ce10cda579b3d410f9f96da93a5aaac1",
    apk
      "libcap2-2.78-r0"
      "e13be383f18b1fcfe895361d816ff7cfd2b3c265e442bb371c4a234b29b0e4a9"
      "42886a7b4bcde26347c712925c8dc7db202b6029ef9b8c7ee81577ab7bdd8fad",
    apk
      "libcom_err-1.47.4-r0"
      "a75b5955ff57046e33fc2842cfe466dc77d8e68305d5c86c6646b38a069490a2"
      "4723d0fb8e286dc6adb54dd3cdaedcd8db54260f75ee778a5acb4c16922c0f52",
    apk
      "libcurl-8.23.0-r0"
      "64ae89f6e5d318ed5209778232191806ce49644ce9e09540b7d7830a5330d127"
      "1f70ca404818805a6465b615bbfe84ef861488a963d7e630108ebd7fbaa51665",
    apk
      "libeconf-0.8.3-r0"
      "cf0899d49ded0a6891e3cdf1b37887f2ecd77293afe1d8f3cb8937763c83f183"
      "2a791c7957961f830cf31b04f35f814a63afcf633badc9052425ff1cf2f64380",
    apk
      "libelf-0.195-r0"
      "1c108314af454a885ac0b053201db57027470c4f2309412c016897e2a2bf5d0e"
      "78c5a1993342ab1bdcdce30639fd0937e8000f6d0d85cea171f573d31decd036",
    apk
      "libexpat-2.11.0-r0"
      "cf19455af9c5c9dcd3915294d299f743553855519431bba38577b8c4a23c4373"
      "3779d8b0dfac33f82fd4ca0749318066e6beabe77cd788aa2d9f502e74a87b07",
    apk
      "libfdisk-2.42.3-r1"
      "061e5c9c82eff00f806bd51bdd414d3ff6aaec99de02ed4c1b60f3e13578e2b7"
      "9775aae10e103c128e6b8424585f5d2dac6d8e8e386cc8365a46358ccd6aa7d0",
    apk
      "libidn2-2.3.8-r0"
      "d02ffda4510652f89c5fb89cd2e7ff721afb0c74e7d75476ad60bebe7ac0ae20"
      "7d038ac558dde464964b033ce5126dd2eaf84cc414dc15e77c5424a321d0ebee",
    apk
      "libmnl-1.0.5-r2"
      "0ca382c70f78affef3a4a28016aab25ad8c3ccf1bcdad59f3968d4536a7b2478"
      "3693162ff7c27998dbbb2da1c4bd9072079cd55af1fa3d6d2ade51d276e20157",
    apk
      "libmount-2.42.3-r1"
      "a2a6fc6aab7a59c70ec060f5fb8c950be42d1a017934bf32e5dd6984eaab15cc"
      "e2ae003260f2c1ec13666c6e108d5e8e3d64974b0667166a02432bd3be263a7a",
    apk
      "libncursesw-6.6_p20260516-r0"
      "51a7aa4b3ec40b144d0801c0544e0a9f62e2a41d04b6067bb5e95786040741c6"
      "cf8caa8a88bc4ce9d9e395567fefaf9ef7fbd55c50ae6155b35c1b58f3755023",
    apk
      "libnftnl-1.3.1-r0"
      "8b31395671e910c294d7f0e29d3ac3c7efe9d89264db255f39aa9944dd4b6cac"
      "2f4cf35959fde00fdba0dd35ef12a6739739b504e8319c97e30bd4834f98d924",
    apk
      "libpsl-0.21.5-r3"
      "b31e91371425d5f80c1db5cba2a849956b65c802add0b49de844b2ca961aa8da"
      "ec665a344b6e887f00f0a47015cc732c3a281b69e84641dc8662ea234fde6cdb",
    apk
      "libsmartcols-2.42.3-r1"
      "e2a4b6c2e2f493100305b0e62b9b10454611a49625534b1b06a3bc8aa0087818"
      "5e3a457257d9c0e6799ab5d544ca4f172c4e19e02adcde94c72343ed3f6d8b26",
    apk
      "libunistring-1.4.2-r0"
      "58abfcbce2459071c505771a572a79953d6043d72b643ed0d5285ca39cdaf85c"
      "3aa6030e603e34d96192742f327c0509f409c6769ce2e7b1463685dede38d714",
    apk
      "libuuid-2.42.3-r1"
      "9ce20c7ffe2ccaa7c321893c10564abbca13c3f2edb82f60a35f1f68e004f86c"
      "8306e5bb577696c9069fe1dfd9e1dcc39d2d481c6a1b0e707fd03c3e21aa6aa2",
    apk
      "ncurses-terminfo-base-6.6_p20260516-r0"
      "e0c546b9461bdce206a90bc720cb69aa4628b5a5b8d908c3e5084e00f28f6a9d"
      "ce83be6d0bd10584a53c3a5868cc1595ce5f0f8e0b621f8f7f70b6144e521fc9",
    apk
      "nghttp2-libs-1.70.0-r0"
      "7ef451f4dcdc065aa872c2f3c78b9d9bb4348caa5bcc70dee0c9e1fcf8e4c1fd"
      "f0c4014eb2f10308dcdfd84cd49c121673c7b78cb8182b6e7a1388d8ae112a3b",
    apk
      "pcre2-10.49-r0"
      "03efd0b29f7f38deb10a9ccb54f56e19683eb7ac27eb1f347e6dbd2e59ea000d"
      "2919897914820f42a17a8d7d37df310d2dfad1c82ebe5f539cc5c765f916752a",
    apk
      "readline-8.3.3-r1"
      "9f0ae0923c02b0d6aba62e9173542b65396ba3f0efefcbf087ea32f1120e7b34"
      "766911ecb986a6c5cf0841a6b556cd1e9dbbf22b3559726de32416486cd15c81",
    apk
      "setarch-2.42.3-r1"
      "10c2df054ee731b9cd9da771ef64d1275ff37385a53eaf71db798e756d9501e3"
      "14098fdd87c4247acbee0513147eb2defd17fb850913e45a6dad6cb3e9a4d6b1",
    apk
      "skalibs-libs-2.15.0.0-r0"
      "7ea58fb512067402b519079fcce8a48381eb2b9c690341c4a017aa15f719c198"
      "3301f6ccbeaea49cdd966c7e636898a8612fb8fe964a15f24f6d204b3944c3f3",
    apk
      "utmps-libs-0.1.3.3-r0"
      "d6487b6f260728969191314f6706d4cc62527370e757ec3ac6f7fee8ed38cf88"
      "497f0f1cb51f0e6c1acc338fded0dc7722b1d43ea17bdb749f0d556794f8b2d8",
    apk
      "zstd-libs-1.5.7-r2"
      "2bb5136c89f5b0bbe1554c8915a3b520d5aa63ae2a51d4d821eb81698db5a818"
      "23c6065b0049b2406441564bcf0032515a43f78e80d76fcb85535a3803ef5d4e",

    # zlib, same override pattern. alpine-minirootfs-3.24.1 ships zlib
    # 1.3.2-r0 (`lib/apk/db/installed`), which is missing CVE-2026-85091
    # (fixed in 1.3.2-r1) and CVE-2026-4738 (fixed in 1.4-r0) per the v3.24
    # secdb. git and libcurl in the closure both link so:libz.so.1, so the
    # guest loads it. zlib-1.4-r0 depends only on so:libc.musl and provides
    # so:libz.so.1=1.4, so nothing else moves.
    #
    # Unlike the overrides above, the real file is renamed: the base layer has
    # usr/lib/libz.so.1.3.2 with usr/lib/libz.so.1 pointing at it, and 1.4-r0
    # ships usr/lib/libz.so.1.4 with libz.so.1 pointing at THAT. The overlay
    # replaces the libz.so.1 symlink, so the loader (which resolves the
    # DT_NEEDED soname libz.so.1) gets 1.4. The overlay only adds and replaces
    # paths, so build.sh then removes the base layer's old libz.so.1.3.2 (and
    # moves zlib's db file entry to libz.so.1.4); otherwise a file-level scanner
    # would report this override's own CVEs against the image.
    #
    # DROP THIS once `alpine_release` reaches a minirootfs carrying >= 1.4-r0.
    apk
      "zlib-1.4-r0"
      "d3e30d012a3445222b0b4a28f1d4d97ce67387f8b48561921111696da174f0de"
      "7b05bc778b8b25cd880835b40114182bd4d1581717504d0129c810c0a14291cb",

    # Base-layer override added by `pkgmgr alpine-pins --update`: the
    # alpine-minirootfs-3.24.4 base layer ships libcrypto3 3.5.9-r0, missing
    # 3.5.9-r1 (CVE-2026-88822, CVE-2026-88823, CVE-2026-95691, CVE-2026-95692, CVE-2026-107496).
    # DROP THIS once `alpine_release` reaches a minirootfs carrying >= 3.5.9-r1.
    apk
      "libcrypto3-3.5.10-r0"
      "98038bb712e8e3e9c89e892760c509c4ae2f48a8052d5a5d10973b69c0379ee2"
      "4d83ddbbfb98473a7a203abcef0388a1ded210d9e08d9605cc3efb1f5904c817",

    # Base-layer override added by `pkgmgr alpine-pins --update`: the
    # alpine-minirootfs-3.24.4 base layer ships libssl3 3.5.9-r0, missing
    # 3.5.9-r1 (CVE-2026-88822, CVE-2026-88823, CVE-2026-95691, CVE-2026-95692, CVE-2026-107496).
    # DROP THIS once `alpine_release` reaches a minirootfs carrying >= 3.5.9-r1.
    apk
      "libssl3-3.5.10-r0"
      "48f49e5943321632c10d331fe6b27e4e5340df1573f5ee3a42fbe37b63311dc4"
      "f854b75592662f5cf4057386deda2af70b88cf24c688ab516c45bb08039534a4",

    # Base-layer override added by `pkgmgr alpine-pins --update`: the
    # alpine-minirootfs-3.24.4 base layer ships busybox 1.37.0-r31, missing
    # 1.37.0-r32 (CVE-2026-140044).
    # DROP THIS once `alpine_release` reaches a minirootfs carrying >= 1.37.0-r32.
    apk
      "busybox-1.37.0-r35"
      "98d432c13f7dfcfa0e8d2c5d7e10a4f7a8d82149fb29cf22ca717b94fd96c6c9"
      "a3b1ce37f7196f6996a01815b530cbabbef2240880d453302b5a6e5bc9f24dc2",

    # Base-layer override added by `pkgmgr alpine-pins --update`: the
    # alpine-minirootfs-3.24.4 base layer ships busybox-binsh 1.37.0-r31, missing
    # 1.37.0-r32 (CVE-2026-140044).
    # DROP THIS once `alpine_release` reaches a minirootfs carrying >= 1.37.0-r32.
    apk
      "busybox-binsh-1.37.0-r35"
      "85d13cc9ae34f3d91be5faa35887691a8297cc88df1c0cafde5a9ee10850b238"
      "be137b9cc3e728ce2535d1f32eaeb7700865e7595562c61a2962913e21bf7b6e",

    # Base-layer override added by `pkgmgr alpine-pins --update`: the
    # alpine-minirootfs-3.24.4 base layer ships ssl_client 1.37.0-r31, missing
    # 1.37.0-r32 (CVE-2026-140044).
    # DROP THIS once `alpine_release` reaches a minirootfs carrying >= 1.37.0-r32.
    apk
      "ssl_client-1.37.0-r35"
      "f4b4e14d4497ae214c77ecd3b2a0715819f00dcd4034d6a41cc7a0273a3c7349"
      "80d68aab6e9dbab419e3c0b1db4ad09ba3bd383fcb70661508fc2f1a2625bbcf",

    # Base-layer override added by `pkgmgr alpine-pins --update`: the
    # alpine-minirootfs-3.24.4 base layer ships musl 1.2.6-r3, missing
    # 1.2.6-r5 (OVE-20261229-0001).
    # DROP THIS once `alpine_release` reaches a minirootfs carrying >= 1.2.6-r5.
    apk
      "musl-1.2.6-r5"
      "04912da3d3c9e625407deda74692705f3d714eb9ff9bf0d3a051fe3dede515ac"
      "68a66da8e260dfc2b9e9e79ca7dc27a86761f2ef37ce528691e4f703fd8b004a",

    # Base-layer override added by `pkgmgr alpine-pins --update`: the
    # alpine-minirootfs-3.24.4 base layer ships musl-utils 1.2.6-r3, missing
    # 1.2.6-r5 (OVE-20261229-0001).
    # DROP THIS once `alpine_release` reaches a minirootfs carrying >= 1.2.6-r5.
    apk
      "musl-utils-1.2.6-r5"
      "c64e9e210b0dac440480f9456ff27e59459395eb4107af148dd46cd7df14e03f"
      "d631fd288e7e80895ffa25afc0bd37ee56396c6c4a2cb0235503855f458531d2",
  ],

  cmd = "./build.sh",

  outputs = {
    rootfs = { glob = "usr/share/microvm-rootfs/rootfs.img" } | OutputData,
  },

  attrs =
    {
      upstream_version = alpine_release,
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%%"
              set -e
              r=/usr/share/microvm-rootfs/rootfs.img
              test -s $r
              # ext4 superblock magic 0xEF53 at byte 1080
              test "$(od -An -tx1 -j1080 -N2 $r)" = ' 53 ef'
            "%%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
