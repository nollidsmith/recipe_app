#!/usr/bin/env sh
# Validate the required headings in a pull-request body.
# The GitHub Actions workflow supplies PR_BODY only for pull_request events.

set -eu

body=${PR_BODY-}
if [ -z "$body" ]; then
  printf '%s\n' 'PR body check failed: pull-request body is empty or unavailable.' >&2
  exit 1
fi

missing=0
while IFS= read -r section; do
  [ -n "$section" ] || continue
  if ! printf '%s' "$body" | grep -Fq -- "$section"; then
    printf 'PR body check failed: missing section %s\n' "$section" >&2
    missing=1
  fi
done <<'EOF'
## Task
## Summary
## Acceptance criteria (from task file)
## Agent sign-offs
## Human review
## Regression safety / contracts (required — see `AGENTS.md` § 7)
## Review artifact
## Risk
## Redlines
## Out of scope (for this pull request)
EOF

if [ "$missing" -ne 0 ]; then
  exit 1
fi

printf '%s\n' 'PR body check passed.'
