#!/usr/bin/env sh
# Fixture coverage for the pull-request body contract checker.

set -eu

test_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
checker="$test_dir/test-pr-body-contract.sh"
template=$(CDPATH='' cd -- "$test_dir/../../.." && pwd)/.github/pull_request_template.md

body=$(sed 's/^ *//' "$template")
if ! PR_BODY="$body" sh "$checker" >/dev/null; then
  printf '%s\n' 'PR body fixture failed: the committed template should pass.' >&2
  exit 1
fi

if PR_BODY='## Task' sh "$checker" >/dev/null 2>&1; then
  printf '%s\n' 'PR body fixture failed: an incomplete body should fail.' >&2
  exit 1
fi

printf '%s\n' 'PR body contract fixtures passed.'
