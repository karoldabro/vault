#!/usr/bin/env python3
"""Inventory vault/ files not on any base branch, across in-repo-vault repos.

Output TSV: repo, where, file, state
  where = worktree path (uncommitted) or branch:<ref> (committed only on that branch)
  state = absent | differs | identical  (vs the repo's integration branch)
"""
import subprocess, sys, os, json

REPOS = sys.argv[1:]
BASES = ["origin/development", "origin/main", "origin/master"]


def git(repo, *a, check=True):
    r = subprocess.run(["git", "-C", repo, *a], capture_output=True, text=True)
    if check and r.returncode:
        return ""
    return r.stdout


def refs_exist(repo, refs):
    return [b for b in refs if git(repo, "rev-parse", "--verify", "-q", b + "^{commit}")]


def tree_files(repo, ref):
    return set(git(repo, "ls-tree", "-r", "--name-only", ref, "--", "vault/").split("\n")) - {""}


def blob(repo, ref, path):
    return git(repo, "rev-parse", "-q", "--verify", f"{ref}:{path}").strip()


rows = []
for repo in REPOS:
    name = os.path.basename(repo)
    bases = refs_exist(repo, BASES)
    integ = bases[0] if bases else None  # development first, then main, master
    base_files = set().union(*(tree_files(repo, b) for b in bases)) if bases else set()
    # uncommitted, every worktree
    wts = [l[9:] for l in git(repo, "worktree", "list", "--porcelain").split("\n") if l.startswith("worktree ")]
    for wt in wts:
        if not os.path.isdir(wt):
            continue
        out = git(wt, "status", "--porcelain", "-uall", "--", "vault/")
        top = git(wt, "rev-parse", "--show-toplevel").strip()
        for line in out.split("\n"):
            if not line.strip():
                continue
            code, path = line[:2], line[3:]
            if " -> " in path:
                path = path.split(" -> ")[1]
            path = path.strip('"')
            if "D" in code:
                rows.append((name, wt, path, "deleted-locally"))
                continue
            full = os.path.join(top, path)
            if os.path.isdir(full):
                continue
            ib = blob(repo, integ, path) if integ else ""
            if not ib:
                st = "absent"
            else:
                h = subprocess.run(["git", "-C", repo, "hash-object", full], capture_output=True, text=True).stdout.strip()
                st = "identical" if h == ib else "differs"
            rows.append((name, wt, path, st))
    # branch-only vault files
    brs = [b for b in git(repo, "for-each-ref", "--format=%(refname:short)", "refs/heads", "refs/remotes").split("\n")
           if b and not b.endswith("/HEAD") and b not in BASES and b != "origin"]
    seen = {}
    for b in brs:
        added = git(repo, "log", "--format=", "--name-only", "--diff-filter=A", b, *("^" + x for x in bases), "--", "vault/")
        tip = tree_files(repo, b)
        for p in set(added.split("\n")) - {""}:
            if p in tip and p not in base_files:
                bl = blob(repo, b, p)
                seen.setdefault((p, bl), []).append(b)
    for (p, bl), bs in sorted(seen.items()):
        rows.append((name, "branch:" + ",".join(sorted(bs)), p, "absent"))

for r in rows:
    print("\t".join(r))
