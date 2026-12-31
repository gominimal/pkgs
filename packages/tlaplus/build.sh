#!/bin/sh
# Builds tla2tools.jar from source with the JDK alone (javac + jar), mirroring
# upstream's Ant `compile` + `dist` targets in
# tlatools/org.lamport.tlatools/customBuild.xml. Upstream's release pipeline
# drives that Ant file through Maven/Tycho, which would need Eclipse p2 and
# Maven Central at build time; the Ant targets themselves need nothing but the
# JDK and the jars vendored in the source tree's lib/ directory, so the build is
# offline and needs neither Ant nor Maven.
set -eu

TOP=$(pwd)
cd tlatools/org.lamport.tlatools

ROOT=$(pwd)
CLASSES="$ROOT/minimal-classes"
rm -rf "$CLASSES"
mkdir -p "$CLASSES"

# TLC's version is its build time: TLCGlobals formats the manifest's
# Build-TimeStamp as "Version 2026.12.16.022133", and reports the current time
# when there is none. Take the value from the manifest of the tla2tools.jar
# attached to the same GitHub release, so both report the same version.
case "$MINIMAL_ARG_VERSION" in
  1.8.0) build_timestamp=2026-12-16T02:21:33.585Z ;;
  *)
    echo "tlaplus: set build_timestamp for $MINIMAL_ARG_VERSION" >&2
    exit 1
    ;;
esac

# --- compile (customBuild.xml target "compile") ------------------------------
# Upstream compiles with release 11 and debug=true. Sorted source list so the
# javac invocation does not depend on directory order.
find src -name '*.java' | LC_ALL=C sort > "$ROOT/sources.txt"
CP=$(find lib/javax.mail lib/jline lib/gson lib/lsp lib/prettier4j-*.jar -name '*.jar' | LC_ALL=C sort | paste -sd: -)
javac -nowarn -encoding UTF-8 -g --release 11 \
  -cp "$CP" -d "$CLASSES" @"$ROOT/sources.txt"

# Resources: Ant copies src/**/*.* minus *.java, editor backups, the stale
# javacc snapshots (*.09-09-07 ...), *.jpg, and its default excludes
# (.gitignore).
(cd src && find . -type f -name '*.*' | LC_ALL=C sort) | while IFS= read -r f; do
  case "$f" in
    *.java | *.jpg | *'.~'* | *'##'* | *.09-09-07 | *.09-07-02 | *.11-02-10 | */.gitignore) continue ;;
  esac
  mkdir -p "$CLASSES/$(dirname "$f")"
  cp "src/$f" "$CLASSES/$f"
done

# --- dist (customBuild.xml target "dist") ------------------------------------
# Upstream folds the prebuilt jars it vendors in lib/ into tla2tools.jar:
# javax.mail (TLC's -mail option), JLine and Gson (the REPL, JSON), LSP4J (the
# debugger) and prettier4j (the formatter). Extract each into a scratch dir and
# keep what the Ant patternsets keep.
merge() { # jar, find(1) tests selecting the files to keep
  jar=$1
  shift
  rm -rf "$ROOT/x" && mkdir -p "$ROOT/x"
  (cd "$ROOT/x" && jar --extract --file "$ROOT/$jar" && find . -type f "$@" | LC_ALL=C sort) > "$ROOT/keep.txt"
  test -s "$ROOT/keep.txt" || { echo "tlaplus: nothing to keep from $jar" >&2; exit 1; }
  while IFS= read -r f; do
    mkdir -p "$CLASSES/$(dirname "$f")"
    cp "$ROOT/x/$f" "$CLASSES/$f"
  done < "$ROOT/keep.txt"
}
merge lib/javax.mail/mailapi-*.jar ! -path './javax/mail/search/*' \
  '(' -name '*.class' -o -path ./META-INF/LICENSE.md -o -path ./META-INF/mailcap ')'
merge lib/javax.mail/smtp-*.jar -name '*.class'
merge lib/javax.mail/javax.activation_*.jar -name '*.class' ! -path './org/*'
for j in terminal console builtins reader; do
  merge lib/jline/jline-$j-*.jar -name '*'
done
merge lib/gson/gson-*.jar -name '*'
merge lib/lsp/org.eclipse.lsp4j.debug_*.jar -name '*.class'
merge lib/lsp/org.eclipse.lsp4j.jsonrpc_*.jar -name '*.class'
merge lib/lsp/org.eclipse.lsp4j.jsonrpc.debug_*.jar -name '*.class'
merge lib/prettier4j-*.jar -name '*.class'
: > "$CLASSES/META-INF/javamail.default.address.map"
# Upstream's Ant file asks for gson-LICENSE.txt, which does not exist, so its
# own jar lacks Gson's license.
cp doc/License.txt lib/jline/jline-LICENSE.txt lib/gson/gson-LICENSE \
  src/org/apache/commons/math3/CommonsMath-LICENSE.txt \
  src/org/apache/commons/math3/CommonsMath-NOTICE.txt "$CLASSES/"

# Ant's jar-level excludes.
rm -f "$CLASSES/README.txt" "$CLASSES/heapstats.jfc" "$CLASSES/jpf.properties"
rm -f "$CLASSES"/tlc2/tool/fp/*.tla "$CLASSES"/tlc2/value/*.tla "$CLASSES"/pcal/*.tla
rm -rf "$CLASSES/META-INF/maven"

# Upstream's manifest minus the fields that stamp the build host and user
# (Built-By, Ant-Version) and Implementation-Version's date. The git fields
# are the release tag's; TLCGlobals.getRevision() reads X-Git-ShortRevision.
short_rev=$(printf '%s' "$MINIMAL_ARG_COMMIT" | cut -c1-7)
cat > "$ROOT/manifest.txt" <<EOF
Manifest-Version: 1.0
Implementation-Title: TLA+ Tools
Implementation-Version: $MINIMAL_ARG_VERSION
Implementation-Vendor: Microsoft Corp.
Main-class: tlc2.TLC
Class-Path: CommunityModules-deps.jar CommunityModules.jar
Build-TimeStamp: $build_timestamp
X-Git-Tag: v$MINIMAL_ARG_VERSION
X-Git-Revision: $MINIMAL_ARG_COMMIT
X-Git-ShortRevision: $short_rev
Application-Name: TLC
permissions: all-permissions
EOF

# Reproducible jar: sorted entries, directory entries included, one fixed
# timestamp (see DeterministicJar.java for why `jar --create` can't do this).
mkdir -p "$OUTPUT_DIR/usr/share/tlaplus"
java "$TOP/DeterministicJar.java" \
  "$OUTPUT_DIR/usr/share/tlaplus/tla2tools.jar" "$ROOT/manifest.txt" "$CLASSES"

# --- launchers ---------------------------------------------------------------
# The jar's three main tools: tlc2.TLC (the manifest Main-class), tla2sany.SANY
# (parser / semantic checker) and pcal.trans (PlusCal translator). TLC prints a
# warning unless the JVM runs the parallel GC, and upstream's own TLCRunner
# passes -XX:+UseParallelGC, so the tlc launcher does too. tla2tex.TLA is not
# wrapped: it shells out to LaTeX, which this package does not ship.
mkdir -p "$OUTPUT_DIR/usr/bin"
launcher() { # name, main class, extra JVM flags
  cat > "$OUTPUT_DIR/usr/bin/$1" <<EOF
#!/bin/sh
# Set JAVA_OPTS for extra JVM flags, e.g. JAVA_OPTS=-Xmx8g.
exec java $3 \${JAVA_OPTS:-} -cp /usr/share/tlaplus/tla2tools.jar $2 "\$@"
EOF
  chmod 0755 "$OUTPUT_DIR/usr/bin/$1"
}
# TLC looks up the host name tlaplus-execution-stats-collection01 on every run
# and, where the network answers, sends execution statistics there without
# asking. The launcher sets that name to one Java rejects without a DNS query.
# A site that wants the statistics can set the property in JAVA_OPTS, and
# ~/.tlaplus/esc.txt still opts in to TLC's public ones.
#
# tlc gets its own wrapper: TLC defaults to ONE worker, so on a multi-core box
# it leaves most of the machine idle (a 1.3M-state spec ran 86 s with one
# worker, 20 s with `-workers auto` on 6 cores). The wrapper passes
# `-workers auto` unless the caller gave -workers itself, so an explicit
# `-workers 1` (or N) still wins.
cat > "$OUTPUT_DIR/usr/bin/tlc" <<EOF
#!/bin/sh
# Set JAVA_OPTS for extra JVM flags, e.g. JAVA_OPTS=-Xmx8g.
# Uses every CPU unless -workers is given (TLC's own default is one worker).
nostats='-Dutil.ExecutionStatisticsCollector.domain=[off]'
for a in "\$@"; do
  if [ "\$a" = -workers ]; then
    exec java -XX:+UseParallelGC "\$nostats" \${JAVA_OPTS:-} -cp /usr/share/tlaplus/tla2tools.jar tlc2.TLC "\$@"
  fi
done
exec java -XX:+UseParallelGC "\$nostats" \${JAVA_OPTS:-} -cp /usr/share/tlaplus/tla2tools.jar tlc2.TLC -workers auto "\$@"
EOF
chmod 0755 "$OUTPUT_DIR/usr/bin/tlc"
launcher sany tla2sany.SANY ""
launcher pcal pcal.trans ""
