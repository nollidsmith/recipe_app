# Session Notes

Use this file for concise handoff context between sessions.

## Current status

- T-018 is in progress: protected GitHub Actions deployment to Hostinger.
- Added a frontend design reference to `AGENTS.md` based on Apple’s official HIG
  principles, with explicit guidance against copying Apple assets or branding.

## Notes

- Keep this file free of secrets and sensitive personal information.
- Local uncommitted deployment workflow changes build and verify `dist/`, back up
  the current Hostinger release, and sync it over SSH after checks pass.
- Added Playwright browser smoke coverage for public boot, protected-route
  redirects, lazy route loading, and post-deploy/rollback verification; local
  browser tests pass.
- The GitHub `production` environment secrets have been configured, including
  the private `recipe-imports` bucket service-role key and Session Pooler DB URL.
- Fixed the local rollback bug in `.github/workflows/recipe-app-checks.yml` so
  automatic restoration preserves `.deploy-backups` while clearing the web root.
- After the fix, typecheck, Vitest (13 files / 45 tests), build, and CI preflight
  regression checks pass. The first live deployment and external secret
  configuration remain outstanding.
- The design guidance and TODO workflow are local changes; TODO items remain until
  their associated implementation and release work is complete.
- Completed a local frontend review against the Apple HIG-inspired PantryPilot
  guidance: added consistent keyboard focus treatment, improved destructive-action
  names and busy/error semantics, enlarged recipe disclosure targets, and added
  mobile safe-area spacing. Accessibility coverage now includes recipe action names.
- Frontend checks pass after the review: typecheck, 13 Vitest files / 47 tests,
  production build, and `git diff --check`. Contrast and full browser/screen-reader
  verification remain follow-up items because no axe or device matrix is configured.
- Development testing audit: the repository contains the fail-closed
  `development-live` workflow job and `scripts/run-development-auth-smoke.sh`,
  but local onboarding does not yet document the Development project/test
  account, the push integration job still uses legacy `SUPABASE_TEST_*` names,
  and the live script verifies API OAuth initiation rather than a real browser
  Google sign-in. Hosted GitHub/Supabase state was not inspected or changed.
- Added `test:browser:development` and an authenticated Development Playwright
  smoke that signs in, opens `/recipes/new`, and signs out. The Development
  workflow now runs this browser path with the disposable test account.
- Production browser error fixed: the GitHub `production` environment's
  `SUPABASE_PRODUCTION_ANON_KEY` had contained a privileged Supabase secret
  key. Replaced it with the Production publishable key and reran the main
  deployment. Live verification confirms the served bundle contains the
  publishable key, contains the Production Supabase URL, and contains no
  `sb_secret` value. The formerly exposed Supabase secret still needs a
  separate usage audit and revocation decision.
- PR #40's Development browser gate exposed a test-isolation issue: the
  unauthenticated smoke did not clear persisted browser storage, so a stale
  session could redirect `/login` to `/`. Added clean local/session storage
  initialization before each smoke test; local browser smoke now passes.
- Configured the GitHub Development environment with the Development Supabase
  URL, browser-safe publishable key, and disposable test-account credentials;
  no credential values are stored in this note.
- Selected the revised red/blue stacked PantryPilot logo concept and integrated
  it as a shared brand component across navigation, authentication, reset,
  OAuth callback, loading, coming-soon, favicon, and Apple touch-icon surfaces.
  The selected PNG is stored at `public/brand/pantrypilot-logo.png`.
- Logo integration checks pass: typecheck, 13 Vitest files / 46 tests,
  production build, and local Safari verification on the authenticated hub.
- Item 2 cost-control implementation is in progress: added atomic per-user quotas plus a shared 3,000-scan monthly cap, usage/provider-attempt settlement RPCs, Edge Function rate/concurrency/queue limits, provider response-size and 429 safeguards, and documentation. Development migration and both Edge Functions are deployed; read-only verification confirms the policy, usage ledger, and RPCs, and unauthenticated function smoke checks return 401. Local typecheck, Vitest, build, and recipe-import contract checks pass. The paid scan paywall is tracked as a future TODO. Signed-in Development import verification and Google Cloud budget-alert configuration remain outstanding.
