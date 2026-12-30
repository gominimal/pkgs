let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-bootstrap = import "../base-bootstrap/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let make = import "../make/build.ncl" in
let patch = import "../patch/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "3.55.0" in
{
  name = "sqlite",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "fts5-cve-2026-12.patch" } | Local,
    { file = "cve-2026-12-30.patch" } | Local,
    {
      # ⚠ Nothing below derives from `version` above: the mirrored archive name
      # carries the zero-padded release number (major, then two digits per
      # component, then 00: 3.x.y -> 3xxyy00) and the
      # sha256 is its own copy. A bump must change all three together — this
      # line was left on 3500400 while version+sha256 moved to 3.53.3, so every
      # build failed HashMismatch until the 3.53.3 archive was mirrored.
      url = "gs://minimal-staging-archives/sqlite-autoconf-3550000.tar.gz",
      sha256 = "1d9c4569215c99f8e8e1c4a8aa405a89105de45bb1ce010a6bfba9dfa74049e8"
    } | Source,
    base-bootstrap,
    make,
    patch,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    zlib,
  ],

  cmd = "./build.sh",
  outputs = {
    sqlite3 = { glob = "usr/bin/sqlite3" } | OutputBin,
    libs = { glob = "usr/lib/libsqlite3.so*" } | OutputLib,

    includes = { glob = "usr/include/sqlite3*.h" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "blessing",
      source_provenance = {
        category = 'GithubRepo,
        owner = "sqlite",
        repo = "sqlite",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/sqlite3 --version",

    # fts5-cve-2026-12.patch, from upstream's own regression tests for each
    # fix (fts5aux.test 19.*, fts5misc.test 34.0-34.2):
    # - CVE-2026-154741 / CVE-2026-152923: the hidden column named after an
    #   fts5 table now reads as NULL (it was the cursor's integer id, which
    #   any auxiliary function accepted, even for another statement's
    #   cursor), and an integer is refused where a cursor is expected.
    # - CVE-2026-154739: with pgsz=65536 a leaf page could hold 65536 bytes or
    #   more, overflowing its 16-bit size field; the row must read back and
    #   the index must pass integrity-check.
    fts5-backports =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%"
              set -u
              fail() { echo "FAIL: $*" >&2; exit 1; }

              out=$(/usr/bin/sqlite3 :memory: "
                CREATE VIRTUAL TABLE t1 USING fts5(x);
                INSERT INTO t1 VALUES(1), (2), (3);
                SELECT t1, typeof(t1) FROM t1('1');") || fail "fts5 query failed: $out"
              [ "$out" = "|null" ] || fail "column t1 reads '$out', expected '|null'"

              if err=$(/usr/bin/sqlite3 :memory: "
                CREATE VIRTUAL TABLE t1 USING fts5(x);
                INSERT INTO t1 VALUES(1), (2), (3);
                SELECT highlight(x, 0, '[', ']') FROM t1;" 2>&1); then
                fail "highlight() accepted an integer as a cursor: $err"
              fi
              case $err in
                *"no such cursor"*) ;;
                *) fail "highlight() on an integer: expected 'no such cursor', got: $err" ;;
              esac

              out=$(/usr/bin/sqlite3 :memory: "
                CREATE VIRTUAL TABLE ft USING fts5(body);
                INSERT INTO ft(ft, rank) VALUES('pgsz', 65536);
                INSERT INTO ft(rowid, body) VALUES(1, replace(hex(zeroblob(200000)), '00', 'a '));
                SELECT rowid FROM ft('a');
                INSERT INTO ft(ft) VALUES('integrity-check');" 2>&1) || fail "pgsz=65536: $out"
              [ "$out" = 1 ] || fail "pgsz=65536: expected rowid 1, got: $out"
              echo "fts5-backports: ok"
            "%
          ],
        ],
      } | Test,

    # cve-2026-12-30.patch, from upstream's own regression tests for the fixes.
    # CVE-2026-162312 has none here: upstream tests it by injecting OOMs.
    trunk-backports =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%"
              set -u
              fail() { echo "FAIL: $*" >&2; exit 1; }
              db() { /usr/bin/sqlite3 -batch -bail :memory: 2>&1; }

              # CVE-2026-161338 (fts5savepoint.test 7.*): a flush re-entered
              # through xSavepoint.
              out=$(db <<'END'
              PRAGMA foreign_keys = ON;
              PRAGMA recursive_triggers = ON;
              CREATE VIRTUAL TABLE t USING fts5(a, tokendata=1);
              INSERT INTO t(t, rank) VALUES('secure-delete', 1);
              INSERT INTO t(rowid, a) VALUES(1, 'aaa w1'), (2, 'aaa w2'), (3, 'aaa w3');
              CREATE TABLE log(x INTEGER PRIMARY KEY);
              INSERT INTO log SELECT rowid FROM t;
              CREATE TRIGGER trg BEFORE DELETE ON log BEGIN
                DELETE FROM t WHERE rowid = old.x;
              END;
              CREATE TABLE fk_child(k REFERENCES t_config(k));
              INSERT OR REPLACE INTO log SELECT rowid FROM t WHERE t MATCH 'aaa';
              INSERT INTO t(t) VALUES('integrity-check');
              SELECT count(*), (SELECT group_concat(x) FROM log) FROM t;
              END
              ) || fail "CVE-2026-161338: $out"
              [ "$out" = '0|1,2,3' ] || fail "CVE-2026-161338: got: $out"

              # CVE-2026-161339 (fts5savepoint.test 10.*): a flush while an
              # ORDER BY rank query reads the table.
              out=$(db <<'END'
              PRAGMA trusted_schema = on;
              PRAGMA foreign_keys = ON;
              CREATE TABLE base(id INTEGER PRIMARY KEY, a);
              CREATE VIRTUAL TABLE t2 USING fts5(x);
              CREATE VIRTUAL TABLE t2v USING fts5vocab(t2, row);
              INSERT INTO t2(t2, rank) VALUES('secure-delete', 1);
              INSERT INTO t2(rowid, x) VALUES(2, 'foo');
              CREATE TABLE fk_child(k REFERENCES t2_config(k));
              CREATE VIEW cv(id, a) AS
                SELECT id, a FROM base WHERE (SELECT count(*) FROM t2v)>=0;
              CREATE VIRTUAL TABLE u USING fts5(a, content=cv, content_rowid=id);
              INSERT INTO u(u, rank) VALUES('pgsz', 32);
              WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i<20)
                INSERT INTO base SELECT i, 'aaa w' || i FROM c;
              INSERT INTO u(rowid, a) SELECT id, a FROM base;
              BEGIN;
              INSERT INTO u(rowid, a) VALUES(999, 'first');
              SAVEPOINT a;
              SAVEPOINT b;
              SAVEPOINT c;
              ROLLBACK TO a;
              INSERT INTO u(rowid, a) VALUES(1000, 'pending zzz');
              DELETE FROM t2 WHERE rowid=2;
              SELECT rowid FROM u
              WHERE u MATCH 'aaa' AND rank MATCH 'highlight(0, ''['', '']'')'
              ORDER BY rank LIMIT 3;
              COMMIT;
              END
              ) || fail "CVE-2026-161339: $out"
              [ "$out" = $'1\n10\n11' ] || fail "CVE-2026-161339: got: $out"

              # CVE-2026-162306 (fts5vocab2.test 10.*): an fts5vocab table on a
              # view that reads no fts5 table must not open.
              if out=$(db <<'END'
              CREATE VIRTUAL TABLE u USING fts5(a);
              INSERT INTO u VALUES('alpha beta');
              CREATE VIRTUAL TABLE f4 USING fts4(body);
              CREATE VIEW d(d) AS SELECT body FROM f4;
              CREATE VIRTUAL TABLE tv USING fts5vocab(d, row);
              INSERT INTO f4(body) SELECT (u+1) || ' id' FROM u WHERE u MATCH '*id';
              SELECT rowid, (SELECT group_concat(term) FROM tv) FROM u
              WHERE u MATCH 'alpha';
              END
              ); then
                fail "CVE-2026-162306: opened: $out"
              fi
              case $out in
                *"no such fts5 table: main.d"*) ;;
                *) fail "CVE-2026-162306: wrong error: $out" ;;
              esac

              # CVE-2026-162305 (rtree1.test 34.*): comments hide two of the
              # auxiliary columns; they must read as NULL.
              out=$(db <<'END'
              CREATE VIRTUAL TABLE rt USING rtree(id,x0,x1,+--
              q,+"
              b --",+
              x);
              INSERT INTO rt VALUES(1,0,1,'abc');
              SELECT * FROM rt_rowid;
              END
              ) || fail "CVE-2026-162305: $out"
              [ "$out" = '1|1|abc||' ] || fail "CVE-2026-162305: got: $out"

              # CVE-2026-162307 (misc007.sql 2600, 2610): a segment root that
              # ends inside a varint.
              if out=$(db <<'END'
              .dbconfig defensive off
              PRAGMA page_size = 512;
              CREATE VIRTUAL TABLE t USING fts4(a);
              CREATE TABLE doc(s);
              WITH RECURSIVE c(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM c WHERE i<150)
              INSERT INTO doc SELECT group_concat(format('w%05d',i), ' ') FROM c;
              INSERT INTO t(a) SELECT s FROM doc;
              INSERT INTO t(a) SELECT s FROM doc;
              CREATE TABLE sd AS
                SELECT level, idx, start_block, leaves_end_block, end_block,
                       hex(root) AS r FROM t_segdir;
              DROP TABLE t_segdir;
              CREATE VIEW t_segdir AS
                SELECT level, idx, start_block, leaves_end_block, end_block,
                       unhex(r) AS root FROM sd;
              UPDATE sd SET r = '01FFFFFFFFFFFFFF';
              INSERT INTO t(t) VALUES('merge=1,2');
              END
              ); then
                fail "CVE-2026-162307: merged a corrupt segment: $out"
              fi
              case $out in
                *"database disk image is malformed"*) ;;
                *) fail "CVE-2026-162307: wrong error: $out" ;;
              esac

              # CVE-2026-162442 (misc005.sql 3100, 3110): each column counts for
              # the height of its expression.
              cols() {
                db <<END
              CREATE TABLE t1(c0 INT,
                g1 AS (abs(abs(abs(abs(c0))))),
                g2 AS (abs(abs(abs(abs(g1))))));
              INSERT INTO t1(c0) VALUES(-7);
              .limit expr_depth $1
              SELECT g2 FROM t1;
              END
              }
              out=$(cols 12) || fail "CVE-2026-162442: $out"
              case $out in *7) ;; *) fail "CVE-2026-162442: got: $out" ;; esac
              if out=$(cols 11); then
                fail "CVE-2026-162442: accepted 12 levels with a limit of 11: $out"
              fi
              case $out in
                *"generated columns nested too deep"*) ;;
                *) fail "CVE-2026-162442: wrong error: $out" ;;
              esac
              echo "trunk-backports: ok"
            "%
          ],
        ],
      } | Test,

    # CVE-2026-119586: .recover copied sqlite_schema.sql verbatim, so a
    # schema entry holding a valid CREATE followed by dot-command lines put
    # those commands into the recovery script, and they ran when the script
    # was piped into sqlite3. This is command injection, not memory
    # corruption: the test requires .recover to succeed (exit 0) and its
    # output to carry no planted dot-command, and requires that replaying it
    # neither runs the planted .shell nor prints the planted .print.
    recover-schema-tail =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%"
              set -u
              fail() { echo "FAIL: $*" >&2; exit 1; }
              # No coreutils in the test sandbox: print a file with builtins.
              show() { while IFS= read -r l; do echo "$l"; done < "$1" >&2; }

              # 1. Upstream's own reproducer (test/misc01.sql testcase 400 in
              # check-in d684ccc9ec4e41d8), verbatim: sqlite_schema.sql is
              # "CREATE TABLE t1(a,b,c);" then a newline and ".print hello".
              /usr/bin/sqlite3 > upstream.out 2> upstream.err <<'END'
              .open --hexdb
              | size 8192 pagesize 4096 filename unk.db
              | page 1 offset 0
              |      0: 53 51 4c 69 74 65 20 66 6f 72 6d 61 74 20 33 00   SQLite format 3.
              |     16: 10 00 01 01 00 40 20 20 00 00 00 00 00 00 00 02   .....@  ........
              |     32: 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 04   ................
              |     48: 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00   ................
              |     96: 00 00 00 00 0d 00 00 00 01 0f ca 00 0f ca 00 00   ................
              |   4032: 00 00 00 00 00 00 00 00 00 00 34 01 06 17 11 11   ..........4.....
              |   4048: 01 55 74 61 62 6c 65 74 31 74 31 02 43 52 45 41   .Utablet1t1.CREA
              |   4064: 54 45 20 54 41 42 4c 45 20 74 31 28 61 2c 62 2c   TE TABLE t1(a,b,
              |   4080: 63 29 3b 0a 2e 70 72 69 6e 74 20 68 65 6c 6c 6f   c);..print hello
              | page 2 offset 4096
              |      0: 0d 00 00 00 00 10 00 00 00 00 00 00 00 00 00 00   ................
              | end unk.db
              .recover
              END
              rc=$?
              [ "$rc" -eq 0 ] || { show upstream.err; fail "upstream reproducer: sqlite3 exited $rc"; }
              /usr/bin/grep -qx 'CREATE TABLE t1(a,b,c);' upstream.out \
                || { show upstream.out; fail "upstream reproducer: recovered schema missing CREATE TABLE t1"; }
              if /usr/bin/grep -q 'print hello' upstream.out; then
                show upstream.out; fail "upstream reproducer: .recover emitted the planted '.print hello'"
              fi

              # 2. The attack itself: plant .shell and .print lines after a
              # valid CREATE, recover, and replay the script into a new db.
              # The CLI turns SQLITE_DBCONFIG_DEFENSIVE on by default, which
              # makes sqlite_schema read-only even with writable_schema=ON.
              /usr/bin/sqlite3 evil.db <<'END' || fail "could not build evil.db"
              .dbconfig defensive off
              CREATE TABLE t1(a);
              INSERT INTO t1 VALUES(42);
              PRAGMA writable_schema = ON;
              UPDATE sqlite_schema
                 SET sql = 'CREATE TABLE t1(a);' || char(10)
                        || '.shell echo ran > shell-ran' || char(10)
                        || '.print INJECTED-PRINT'
               WHERE name = 't1';
              END
              /usr/bin/sqlite3 evil.db .recover > recovered.sql 2> recover.err
              rc=$?
              [ "$rc" -eq 0 ] || { show recover.err; fail ".recover exited $rc"; }
              if /usr/bin/grep -nE '^[.](shell|system|print)' recovered.sql; then
                fail ".recover output carries a planted dot-command"
              fi
              /usr/bin/sqlite3 replay.db < recovered.sql > replay.out 2>&1
              if /usr/bin/grep -q INJECTED-PRINT replay.out; then
                show replay.out; fail "replaying .recover output ran the planted .print"
              fi
              [ ! -e shell-ran ] || fail "replaying .recover output ran the planted .shell"
              # The recovery itself must still work: table and row survive.
              got=$(/usr/bin/sqlite3 replay.db 'SELECT a FROM t1') || fail "replay.db unreadable"
              [ "$got" = 42 ] || fail "recovered t1 holds '$got', expected 42"
              echo "recover-schema-tail: ok"
            "%
          ],
        ],
      } | Test,
  },
} | BuildSpec
