#!/usr/bin/env sh
# Fail-closed live authentication smoke test for the dedicated Development
# Supabase project. This never runs against production credentials.

set -eu

: "${SUPABASE_DEVELOPMENT_URL:?SUPABASE_DEVELOPMENT_URL is required}"
: "${SUPABASE_DEVELOPMENT_ANON_KEY:?SUPABASE_DEVELOPMENT_ANON_KEY is required}"
: "${SUPABASE_DEVELOPMENT_TEST_EMAIL:?SUPABASE_DEVELOPMENT_TEST_EMAIL is required}"
: "${SUPABASE_DEVELOPMENT_TEST_PASSWORD:?SUPABASE_DEVELOPMENT_TEST_PASSWORD is required}"
: "${SUPABASE_DEVELOPMENT_ORIGIN:?SUPABASE_DEVELOPMENT_ORIGIN is required}"

case "$SUPABASE_DEVELOPMENT_URL" in
  https://*.supabase.co) ;;
  *) printf '%s\n' "SUPABASE_DEVELOPMENT_URL must use https://<project>.supabase.co" >&2; exit 1 ;;
esac

case "$SUPABASE_DEVELOPMENT_ORIGIN" in
  http://*|https://*) ;;
  *) printf '%s\n' "SUPABASE_DEVELOPMENT_ORIGIN must be an http(s) origin" >&2; exit 1 ;;
esac

response_file=$(mktemp)
headers_file=$(mktemp)
credentials_file=$(mktemp)
trap 'rm -f "$response_file" "$headers_file" "$credentials_file"' EXIT HUP INT TERM

python3 - "$credentials_file" <<'PY'
import json
import os
import sys

with open(sys.argv[1], "w", encoding="utf-8") as handle:
    json.dump(
        {
            "email": os.environ["SUPABASE_DEVELOPMENT_TEST_EMAIL"],
            "password": os.environ["SUPABASE_DEVELOPMENT_TEST_PASSWORD"],
        },
        handle,
    )
PY

token_status=$(curl --silent --show-error --output "$response_file" --write-out '%{http_code}' \
  -X POST "$SUPABASE_DEVELOPMENT_URL/auth/v1/token?grant_type=password" \
  -H "apikey: $SUPABASE_DEVELOPMENT_ANON_KEY" \
  -H 'Content-Type: application/json' \
  --data-binary "@$credentials_file")

if [ "$token_status" != "200" ]; then
  printf '%s\n' "Development Supabase password sign-in failed with HTTP $token_status" >&2
  exit 1
fi

access_token=$(python3 - "$response_file" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    payload = json.load(handle)
token = payload.get("access_token", "")
if not token:
    raise SystemExit("Development sign-in response did not contain an access token")
print(token)
PY
)

user_status=$(curl --silent --show-error --output /dev/null --write-out '%{http_code}' \
  "$SUPABASE_DEVELOPMENT_URL/auth/v1/user" \
  -H "apikey: $SUPABASE_DEVELOPMENT_ANON_KEY" \
  -H "Authorization: Bearer $access_token")

if [ "$user_status" != "200" ]; then
  printf '%s\n' "Development Supabase authenticated user check failed with HTTP $user_status" >&2
  exit 1
fi

oauth_redirect=$(python3 - "$SUPABASE_DEVELOPMENT_URL" "$SUPABASE_DEVELOPMENT_ORIGIN" <<'PY'
from urllib.parse import quote
import sys

print(f"{sys.argv[1]}/auth/v1/authorize?provider=google&redirect_to={quote(sys.argv[2], safe='')}")
PY
)

oauth_status=$(curl --silent --show-error --output /dev/null --dump-header "$headers_file" \
  --write-out '%{http_code}' --max-redirs 0 \
  "$oauth_redirect" \
  -H "apikey: $SUPABASE_DEVELOPMENT_ANON_KEY")

case "$oauth_status" in
  301|302|303|307|308) ;;
  *) printf '%s\n' "Development Google OAuth initiation failed with HTTP $oauth_status" >&2; exit 1 ;;
esac

if ! grep -Eiq '^location: https://accounts\.google\.com/' "$headers_file"; then
  printf '%s\n' "Development Google OAuth did not redirect to Google" >&2
  exit 1
fi

logout_status=$(curl --silent --show-error --output /dev/null --write-out '%{http_code}' \
  -X POST "$SUPABASE_DEVELOPMENT_URL/auth/v1/logout" \
  -H "apikey: $SUPABASE_DEVELOPMENT_ANON_KEY" \
  -H "Authorization: Bearer $access_token")

case "$logout_status" in
  200|204) ;;
  *) printf '%s\n' "Development Supabase logout failed with HTTP $logout_status" >&2; exit 1 ;;
esac

printf '%s\n' "Development live auth smoke passed: password session, authenticated user, Google OAuth initiation, and logout."
