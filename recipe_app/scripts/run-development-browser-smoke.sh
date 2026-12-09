#!/usr/bin/env sh
# Run the real-browser smoke against the dedicated Development Supabase project.
# This deliberately requires a disposable test account when invoked directly.

set -eu

: "${SUPABASE_DEVELOPMENT_TEST_EMAIL:?SUPABASE_DEVELOPMENT_TEST_EMAIL is required}"
: "${SUPABASE_DEVELOPMENT_TEST_PASSWORD:?SUPABASE_DEVELOPMENT_TEST_PASSWORD is required}"
: "${VITE_SUPABASE_URL:?VITE_SUPABASE_URL must be set to the Development project for this smoke}"
: "${VITE_SUPABASE_ANON_KEY:?VITE_SUPABASE_ANON_KEY must be set to the Development project for this smoke}"

case "$VITE_SUPABASE_URL" in
  https://*.supabase.co) ;;
  *) printf '%s\n' "VITE_SUPABASE_URL must use https://<project>.supabase.co" >&2; exit 1 ;;
esac

if [ "${VITE_SUPABASE_URL%/}" != "${SUPABASE_DEVELOPMENT_URL%/}" ]; then
  printf '%s\n' "VITE_SUPABASE_URL must match SUPABASE_DEVELOPMENT_URL" >&2
  exit 1
fi

npx playwright test browser-tests/development-auth.spec.ts
