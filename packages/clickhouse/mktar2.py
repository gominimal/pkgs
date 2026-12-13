#!/usr/bin/env python3
"""Deterministic source tarball straight from git objects (not the checkout,
so a case-insensitive filesystem cannot corrupt it, and .gitattributes
export-ignore/export-subst do not apply).

usage: mktar2.py REPO PREFIX OUT.tar
Includes REPO's HEAD tree plus every initialised submodule at its gitlink
commit (one level, like upstream's contrib/update-submodules.sh). A gitlink
whose submodule is not initialised becomes an empty directory.
Entries: sorted by path; mtime 0; uid/gid 0; no owner names; 0644/0755 files,
0755 dirs, symlinks as-is; PAX format."""
import io, os, subprocess, sys, tarfile

repo, prefix, out = sys.argv[1], sys.argv[2].rstrip('/'), sys.argv[3]

def git(cwd, *a, **kw):
    return subprocess.run(['git', '-C', cwd, *a], check=True, stdout=subprocess.PIPE, **kw).stdout

entries = {}   # relpath -> (kind, mode, repo_dir, sha)
dirs = set()

def add_tree(rdir, base, commit):
    for rec in git(rdir, 'ls-tree', '-r', '-z', '--full-tree', commit).split(b'\0'):
        if not rec:
            continue
        meta, path = rec.split(b'\t', 1)
        mode, typ, sha = meta.decode().split()
        rel = (base + '/' if base else '') + path.decode()
        if typ == 'commit':
            sub = os.path.join(repo, rel)
            dirs.add(rel)
            if os.path.exists(os.path.join(sub, '.git')):
                head = git(sub, 'rev-parse', 'HEAD').decode().strip()
                if head != sha:
                    sys.exit(f'{rel}: checked out {head}, gitlink says {sha}')
                add_tree(sub, rel, sha)
            continue
        entries[rel] = (mode, rdir, sha)

add_tree(repo, '', 'HEAD')
for rel in list(entries) + list(dirs):
    p = os.path.dirname(rel)
    while p and p not in dirs:
        dirs.add(p); p = os.path.dirname(p)

def ti(name):
    t = tarfile.TarInfo(f'{prefix}/{name}' if name else prefix)
    t.mtime = 0; t.uid = t.gid = 0; t.uname = t.gname = ''
    return t

# one cat-file --batch process per repo
procs = {}
def blob(rdir, sha):
    p = procs.get(rdir)
    if p is None:
        p = procs[rdir] = subprocess.Popen(['git', '-C', rdir, 'cat-file', '--batch'], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    p.stdin.write(sha.encode() + b'\n'); p.stdin.flush()
    hdr = p.stdout.readline().split()
    size = int(hdr[2]); data = p.stdout.read(size); p.stdout.read(1)
    return data

n = 0
with tarfile.open(out, 'w', format=tarfile.PAX_FORMAT) as tf:
    t = ti(''); t.type = tarfile.DIRTYPE; t.mode = 0o755; tf.addfile(t)
    for rel in sorted(set(entries) | dirs):
        if rel in dirs:
            t = ti(rel); t.type = tarfile.DIRTYPE; t.mode = 0o755; tf.addfile(t)
        else:
            mode, rdir, sha = entries[rel]
            data = blob(rdir, sha)
            t = ti(rel)
            if mode == '120000':
                t.type = tarfile.SYMTYPE; t.linkname = data.decode(); t.mode = 0o777; tf.addfile(t)
            else:
                t.type = tarfile.REGTYPE; t.size = len(data); t.mode = 0o755 if mode == '100755' else 0o644
                tf.addfile(t, io.BytesIO(data))
        n += 1
print(n, 'entries')
