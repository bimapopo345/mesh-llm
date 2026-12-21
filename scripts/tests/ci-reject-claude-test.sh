#!/usr/bin/env bash
# ci-reject-claude.sh rejects Claude-attributed commits and PR bodies.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cd "$work"
git init -q .
git config user.email test@example.invalid
git config user.name test
git commit -q --allow-empty -m "base"
git tag base

check() { "$root/scripts/ci-reject-claude.sh" base; }
assert_pass() { if ! check >/dev/null 2>&1; then echo "FAIL: $1"; exit 1; fi; }
assert_fail() { if check >/dev/null 2>&1; then echo "FAIL: $1"; exit 1; fi; }

# Clean commits pass.
git commit -q --allow-empty -m "clean commit"
assert_pass "clean commit flagged"

# Prose that quotes the markers mid-sentence passes; only trailer and
# footer lines are rejected.
git commit -q --allow-empty -m "discusses the Claude Code generated-with footer in prose"
assert_pass "prose quote flagged"
git reset -q --hard base

# Claude co-author trailer fails.
git commit -q --allow-empty -m "with claude

Co-Authored-By: Claude <noreply@anthropic.com>"
assert_fail "co-author trailer not caught"
git reset -q --hard base

# Claude Code footer fails.
git commit -q --allow-empty -m "footer

Generated with Claude Code"
assert_fail "footer not caught"
git reset -q --hard base

# PR body with a marker fails even when commits are clean.
git commit -q --allow-empty -m "clean again"
assert_pass "clean history flagged before PR body check"
if ! PR_BODY='Generated with Claude Code' check >/dev/null 2>&1; then
  :
else
  echo "FAIL: PR body not caught"; exit 1
fi

# Missing base ref reports an error.
if "$root/scripts/ci-reject-claude.sh" no-such-ref >/dev/null 2>&1; then
  echo "FAIL: missing base ref accepted"; exit 1
fi

echo "ci-reject-claude test OK"
