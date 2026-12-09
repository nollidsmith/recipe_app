# PantryPilot TODO

This is the shared intake list for requested work that has not shipped yet.

## Workflow

1. Add each requested outcome as a checkbox item, with its task ID when one exists.
2. Keep the item here while the work is being implemented and reviewed.
3. Remove the item only after the implementation is complete, required checks pass,
   and the commit has been pushed to GitHub. If the work requires a pull request,
   wait until that pull request is merged.
4. Use the task file in `tasks/` for detailed scope, acceptance criteria, and
   activity history.

## Critical

- [ ] Add Google AI scan quotas and cost controls: per-user limits, request and
  file-size limits, rate limiting, fail-closed behavior, usage logging, abuse
  protections, and budget alerts.
- [ ] Add a paid scan plan/paywall when the free 3,000-scan monthly allowance
  is no longer sufficient.
- [ ] Audit and remove Apple OAuth from the live app and production
  authentication configuration if it is enabled. Requires explicit
  Supabase/production approval before applying hosted configuration changes.
- [ ] Complete recipe-import production readiness (T-009): verify provider
  configuration, queue/cleanup behavior, quotas, private Storage access, failure
  handling, and the signed-in production import flow.
- [ ] Prepare PantryPilot's legal baseline: privacy policy, terms of service,
  data retention/deletion disclosures, AI/Gemini and third-party disclosures,
  contact information, consent language, and age/jurisdiction requirements.
  Requires qualified legal review before publication.

## Medium

- [ ] Build and enable a paid scan plan/paywall when the shared free 3,000-scan
  monthly allowance is no longer sufficient. Keep billing disabled until the
  free-tier capacity needs to be expanded.
- [ ] Reconcile authentication verification (T-003): verify OAuth cancellation
  and provider failures, email verification, password reset, session expiry,
  and production redirect behavior.

## Small

No small items currently.
