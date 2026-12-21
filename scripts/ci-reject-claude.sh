#!/usr/bin/env bash
# Reject Claude-attributed contributions on this repository.
#
# Usage: scripts/ci-reject-claude.sh [BASE_REF]
#
# Scans every commit reachable from HEAD but not BASE_REF (default
# origin/main) for Claude attribution markers, such as
# `Co-Authored-By: Claude …` trailers or the `Generated with Claude Code`
# footer. Also scans $PR_BODY when set, so descriptions are
# checked from CI. Exits non-zero and prints the offending commits.
set -euo pipefail

base_ref="${1:-origin/main}"
# Match trailer/footer lines, not prose that merely quotes them.
pattern='^[^[:alnum:]]*(co-?authored-?by:[[:space:]]*claude|generated with claude)'

status=0

if ! git rev-parse --verify --quiet "$base_ref^{commit}" >/dev/null; then
  echo "::error::Base ref '$base_ref' is not a commit; fetch it before running this script."
  exit 2
fi

if [[ -n "${PR_BODY:-}" ]]; then
  if grep -iEq "$pattern" <<<"$PR_BODY"; then
    echo "::error::The pull request description contains Claude attribution markers."
    status=1
  fi
fi

while IFS= read -r sha; do
  if git log -1 --format='%B' "$sha" | grep -iE "$pattern" >/dev/null; then
    echo "::error::Commit $sha carries Claude attribution:"
    git log -1 --format='  %h %s%n%b' "$sha" | sed 's/^/  /'
    status=1
  fi
done <<<"$(git rev-list --no-merges "$base_ref"..HEAD)"

if [[ $status -ne 0 ]]; then
  echo "::error::Claude-authored contributions are not accepted on this repository, attributed or not. See the AI contribution policy in AGENTS.md."
  exit 1
fi

echo "No Claude attribution found in ${base_ref}..HEAD."
