#!/usr/bin/env bash
# Reject Claude-attributed contributions on this repository.
#
# Usage: scripts/ci-reject-claude.sh [BASE_REF]
#
# Scans every commit reachable from HEAD but not BASE_REF (default
# origin/main) for Claude attribution markers, such as
# `Co-Authored-By: Claude <noreply@anthropic.com>` or the `Generated with
# Claude Code` footer. Also scans $PR_BODY when set, so descriptions are
# checked from CI. Exits non-zero and prints the offending commits.
set -euo pipefail

base_ref="${1:-origin/main}"
pattern='co-?authored-?by:[[:space:]]*(claude|anthropic)|@anthropic\.com|generated with claude'

status=0

if ! git rev-parse --verify --quiet "$base_ref" >/dev/null; then
  echo "::error::Base ref '$base_ref' not found; fetch it before running this script."
  exit 2
fi

if [[ -n "${PR_BODY:-}" ]]; then
  if grep -iEq "$pattern" <<<"$PR_BODY"; then
    echo "::error::The pull request description contains Claude attribution markers."
    status=1
  fi
fi

while IFS= read -r sha; do
  if git log -1 --format='%B' "$sha" | grep -iEq "$pattern"; then
    echo "::error::Commit $sha carries Claude attribution:"
    git log -1 --format='  %h %s%n%b' "$sha" | sed 's/^/  /'
    status=1
  fi
done < <(git rev-list --no-merges "$base_ref"..HEAD)

if [[ $status -ne 0 ]]; then
  echo "::error::Claude-authored contributions are not accepted on this repository. See the CONTRIBUTING policy: LLM-assisted code from Claude may not be contributed, regardless of attribution."
  exit 1
fi

echo "No Claude attribution found in ${base_ref}..HEAD."
