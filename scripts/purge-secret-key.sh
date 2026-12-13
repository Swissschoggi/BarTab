#!/usr/bin/env bash
# Purge the committed SSH key from every commit in this repository.
#
# Deleting the file in a new commit is not enough: the key stays in history and
# anyone who cloned, forked, mirrored or scraped the repo can still read it.
# This script rewrites every commit with git-filter-repo and stops before
# pushing, so you decide when the rewritten history goes out.
#
# Prerequisites:
#   - pipx install git-filter-repo   (or: pip install git-filter-repo)
#   - A clean working tree
#   - A moment when nobody else is pushing
#
# Usage:  ./scripts/purge-secret-key.sh
#
# Afterwards, force-push every rewritten branch and tell collaborators to
# re-clone.

set -euo pipefail

cd "$(dirname "$0")/.."

STAMP=$(date +%Y%m%d-%H%M%S)

# --- Preconditions -----------------------------------------------------------
if ! command -v git-filter-repo >/dev/null 2>&1; then
  echo "git-filter-repo is not installed." >&2
  echo "Install it with:  pipx install git-filter-repo" >&2
  exit 1
fi

if [ -n "$(git status --porcelain)" ]; then
  echo "Working tree is not clean. Commit or stash your changes first." >&2
  exit 1
fi

ORIGIN_URL=$(git remote get-url origin 2>/dev/null || true)
if [ -z "$ORIGIN_URL" ]; then
  echo "No 'origin' remote found. Add it first." >&2
  exit 1
fi

# --- Bring local branches up to date ----------------------------------------
# A local branch that is behind origin would be force-pushed backwards,
# silently dropping commits. Fast-forward first.
git fetch --prune origin
for branch in main dev; do
  git rev-parse --verify --quiet "$branch" >/dev/null || continue
  git rev-parse --verify --quiet "origin/$branch" >/dev/null || continue
  if [ "$(git rev-list --count "origin/$branch..$branch")" -eq 0 ] \
     && [ "$(git rev-list --count "$branch..origin/$branch")" -gt 0 ]; then
    if [ "$branch" = "$(git rev-parse --abbrev-ref HEAD)" ]; then
      git merge --ff-only "origin/$branch"
    else
      git fetch origin "$branch:$branch"
    fi
    echo "Fast-forwarded '$branch' to origin/$branch."
  fi
done

# --- The stash can hold the key too -----------------------------------------
# filter-repo does not rewrite refs/stash, so a stash base pointing at an old
# commit keeps the key blob reachable locally. Save the work as a patch, then
# drop the stash so the object really goes away.
if git rev-parse --verify --quiet refs/stash >/dev/null; then
  STASH_PATCH="../$(basename "$PWD")-stash-$STAMP.patch"
  git stash show -p --include-untracked stash@{0} > "$STASH_PATCH" || true
  echo "Stash saved to: $STASH_PATCH"
  echo "Dropping the stash so the old key blob is not kept alive by it."
  git stash drop
fi

# --- Safety net: a full backup bundle ---------------------------------------
BACKUP="../$(basename "$PWD")-pre-purge-$STAMP.bundle"
git bundle create "$BACKUP" --all
echo "Backup written to: $BACKUP"
echo "Restore with: git clone $BACKUP restored-repo"

# --- Rewrite -----------------------------------------------------------------
# --invert-paths: drop these paths from every commit.
# git-filter-repo removes the origin remote on purpose; it is re-added below.
git filter-repo --invert-paths \
  --path id_nas \
  --path id_nas.pub \
  --force

git remote add origin "$ORIGIN_URL"

# --- Verify ------------------------------------------------------------------
if git log --all --oneline -- id_nas id_nas.pub | grep -q .; then
  echo "Rewrite finished but history still references the key — inspect before pushing." >&2
  exit 1
fi
if git rev-list --all --objects | grep -qE '(^| )id_nas(\.pub)?$'; then
  echo "A blob for the key is still reachable — inspect before pushing." >&2
  exit 1
fi

cat <<EOF

History rewritten and verified. Nothing has been pushed yet.

Next steps:
  1. git push --force-with-lease origin main dev
  2. Check that no other branch on the remote still points at old commits:
       git ls-remote origin
  3. This repository is public, so the old commits may be cached by GitHub
     (and by any mirror or scraped copy). Ask GitHub Support to purge them if
     the key was ever public — and revoke the key on the host regardless.
  4. Delete the backups once you are satisfied:
       rm "$BACKUP" ${STASH_PATCH:+"$STASH_PATCH"}
EOF
