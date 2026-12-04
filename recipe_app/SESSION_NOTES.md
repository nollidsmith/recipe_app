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
