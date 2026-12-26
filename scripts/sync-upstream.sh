#!/usr/bin/env bash
# Rebase this Nintendo DS fork onto a newer upstream Romakase release/ref.
#
# Usage:
#   ./scripts/sync-upstream.sh [target-ref]
#
# Examples:
#   ./scripts/sync-upstream.sh v0.9.0
#   ./scripts/sync-upstream.sh origin/main
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

REMOTE="${UPSTREAM_REMOTE:-origin}"

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "error: working tree has uncommitted changes; commit or stash them first." >&2
  exit 1
fi

echo "==> Fetching ${REMOTE} (including tags)..."
git fetch --tags "$REMOTE"

TARGET="${1:-$(git tag --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1)}"
if [[ -z "$TARGET" ]]; then
  echo "error: could not determine target tag; pass one explicitly." >&2
  exit 1
fi

if ! git rev-parse --verify "${TARGET}^{commit}" >/dev/null 2>&1; then
  echo "error: target ref '${TARGET}' does not exist." >&2
  exit 1
fi

BACKUP_BRANCH="backup/nds-$(date +%Y%m%d-%H%M%S)"
git branch "$BACKUP_BRANCH" HEAD
echo "==> Saved backup branch: ${BACKUP_BRANCH}"

echo "==> Rebasing $(git rev-parse --abbrev-ref HEAD) onto ${TARGET}..."
if git rebase "$TARGET"; then
  echo
  echo "Done! Fork is now rebased onto ${TARGET}."
  echo "Recent commits:"
  git log -n 5 --oneline --decorate
  echo
  echo "Next steps:"
  echo "  1. Verify pkgrel in packages/romakase-ui/PKGBUILD and packages/romakase-theme/PKGBUILD are strictly above ${TARGET}."
  echo "  2. Rebuild the H700 packages with Podman (libretro-melonds, romakase-ui, romakase-theme)."
  echo "  3. Install on the RG35XX Pro via pacman -U and run: sudo romakase-save-overlay"
else
  echo
  echo "Rebase paused on a conflict (usually a pkgrel bump in PKGBUILD)."
  echo "Resolve the conflict, keep pkgrel higher than ${TARGET}, then run:"
  echo "  git add <files> && git commit --no-edit && git rebase --continue"
  echo "To cancel and return to ${BACKUP_BRANCH}, run:"
  echo "  git rebase --abort"
  exit 1
fi
