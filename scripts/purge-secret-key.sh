#!/usr/bin/env bash
# Purge the committed SSH key from every commit in this repository.
#
# Deleting the file in a new commit is not enough: the key stays in history and
# anyone who cloned, forked or mirrored the repo can still read it. This script
# rewrites every commit with git-filter-repo and leaves the force-push to you.
#
# Prerequisites:
#   - pipx install git-filter-repo      (or: pip install git-filter-repo)
#   - A clean working tree
#   - A moment when nobody else is pushing (a rewrite invalidates their clones)
#
# Usage:  ./scripts/purge-secret-key.sh
#
# Afterwards, force-push every rewritten branch and tell collaborators to
# re-clone.

set -euo pipefail

cd "$(dirname "$0")/.."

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

# --- Safety net: a full backup bundle ----------------------------------------
BACKUP="../$(basename "$PWD")-pre-purge-$(date +%Y%m%d-%H%M%S).bundle"
git bundle create "$BACKUP" --all
echo "Backup written to: $BACKUP"
echo "Restore with: git clone $BACKUP restored-repo"

# --- Rewrite -----------------------------------------------------------------
# --invert-paths: drop these paths from the whole tree and every commit.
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

cat <<'EOF'

History rewritten and verified. Nothing has been pushed yet.

Next steps:
  1. git push --force-with-lease origin main dev
  2. Ask every collaborator to re-clone (old clones will re-introduce the key
     if they push).
  3. On GitHub, ask Support to purge cached views / forks of the old commits if
     the repo was public long enough to be cloned or mirrored.
  4. Delete the backup bundle once you are satisfied:
EOF
echo "     rm '$BACKUP'"
