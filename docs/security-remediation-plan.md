# QAMVIO critical data-integrity remediation

Target: `release/flutter-web-v16`

This branch is isolated from the release branch. No production branch changes are made here.

## Scope

- C-1: prevent stale pending cloud backups from overwriting newer snapshots.
- H-4: reject invalid numeric input and enforce sale invariants in the database layer.
- A-1: preserve fuel tank/product/nozzle opening relationships during legacy migration.
- A-2: preserve legacy invoice line discounts and discounted line totals.
- A-3: restrict historical sale edits to authorized roles and retain an audit trail.
- P-1 to P-3: pending exact finding descriptions from the review; do not guess their scope.

## Required verification

1. Unit/widget tests for negative, malformed, non-finite, and excessive discount inputs.
2. Migration fixture with a linked fuel tank, nozzle, and at least one shift.
3. Migration fixture with a discounted invoice; edit/save without changes must preserve totals and balances.
4. Cashier must not edit historical invoices; authorized edits must preserve original history/audit metadata.
5. Backup race test: an older pending snapshot must never replace a newer cloud snapshot.
6. Flutter analyze, tests, Android release build, and relevant CI checks.

## Safety gates

- Keep `release/flutter-web-v16` untouched.
- Keep Payment Hub in test-only mode.
- Do not apply Supabase migrations or enable live payment processing as part of this branch.
- Keep the pull request in Draft until implementation and tests are reviewed.
- Do not merge without explicit approval.
