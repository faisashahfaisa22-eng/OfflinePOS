# QAMVIO POS + Payment + Banking — Follow-up Repository Review

Date: 2026-12-04
Branch: `release/flutter-web-v16`
Scope: payment hub, local mock service/tests, Supabase mock Edge Function and migration, role permissions, payment architecture and current Chrome PWA CI.

## Verified improvements in this review

- The QAMVIO Pay screen is labelled **TEST — NO REAL MONEY** and states that it has no connected bank, wallet, QR, provider or real-money transaction.
- The Flutter mock service is in-memory and has no provider/network client.
- The Supabase Edge Function is explicitly mock-only: it fails closed unless `PAYMENT_MODE=mock`, authenticates the bearer session, validates amount/currency, hashes idempotency keys, and handles duplicate-key replay without creating a second record.
- The mock SQL table has RLS enabled, user-scoped SELECT/INSERT policies, immutable client-side history (no UPDATE/DELETE policy), and a forced `test_only=true` constraint.
- Payment hub navigation is restricted to the local Admin role. This is a UI restriction only, not server authorization for future money movement.
- The Chrome PWA workflow completed successfully on 2026-12-04: Analyze, Flutter tests, encrypted SQLite persistence/wrong-key checks, web release build, offline service-worker and install metadata checks, artifact packaging/upload.
- The Flutter mock service now enforces the same 16–128 character idempotency-key length as the Edge Function and the same maximum amount minor-unit ceiling. Boundary tests were added.
- The Edge Function's input checks were extracted into a pure validation module with Deno tests for idempotency-key boundaries, positive safe-integer amounts, supported currencies, and JSON object shape. A separate least-privilege CI workflow now runs those tests and type-checks the function; the run completed successfully on 2026-12-04.

## Important remaining gaps (not production-ready)

1. **No live provider integration exists.** HesabPay, APS, ATOMA/MTN MoMo and banks are not connected. No provider credentials or contracts were supplied.
2. **The Flutter payment hub uses the in-memory mock service.** It is not wired to the Supabase mock Edge Function. The Supabase endpoint and migration are repository assets only; this review does not establish that they have been deployed or applied.
3. **No POS invoice/payment allocation is implemented.** A mock request cannot mark an invoice paid, issue a financial receipt, post a ledger entry, or reconcile a settlement.
4. **No bank transfer, payout, wallet transfer, refund, QR checkout or hosted checkout is active.** The screen cards describe future capability only.
5. **The current app cannot yet authenticate to the Edge Function.** QAMVIO's current sign-in is local/offline; Supabase initialization is used for encrypted backup, and there is no established Supabase Auth session for the current user. Therefore the Edge Function must not be called from the app yet. Do not manufacture a JWT or use the publishable key as a user identity. A proper business membership + Supabase Auth identity-linking flow must be designed first. The mock table is also scoped by authenticated user ID, not a verified business membership/role model. Local Flutter roles must never authorize future provider calls.
6. **Operational protections are incomplete.** Add server-side rate limits/quotas, monitoring and alerting, structured audit events, secret rotation, backup/restore drills, incident response, and reconciliation exception handling before a provider sandbox or production rollout.
7. **Payment webhook processing is not implemented.** Future integration must verify raw-body signatures and timestamps, prevent replay, persist events safely, fetch authoritative transaction status server-to-server, and reconcile amount/currency/receiver/reference before ledger posting.
8. **The migration has not been confirmed applied.** Apply only to an isolated Supabase test project after review, then verify RLS using separate users and unauthorized requests.
9. **The initial audit's statement that no payment backend existed is now superseded for the mock-only phase.** The new Edge Function is a minimal synthetic-record endpoint, not a provider integration or production payment backend.
10. **The workflow currently has broad `contents: write` permission** because it can generate and push web scaffolding/branding assets. Refactor those repository mutations into a narrowly scoped job/token before treating CI permissions as least-privilege.

## Required next implementation sequence

### Phase A — Safe test environment
- Create a separate Supabase project for test data only.
- Design and implement a real Supabase Auth identity-linking flow for locally created QAMVIO users, including account recovery, device changes, role and business membership checks. Until this exists, do not wire the Flutter app to the Edge Function.
- Apply the mock migration and deploy the mock function with `PAYMENT_MODE=mock`.
- Set `QAMVIO_ALLOWED_ORIGIN` to the exact test origin; do not use wildcard CORS.
- Add automated tests for unauthenticated access, invalid session, invalid/oversized body, invalid amount/currency, idempotency replay and conflicting payload, RLS isolation, and CORS.
- Wire a clearly labelled **test-only** UI client to the mock endpoint only after the test project and configuration are verified. Keep the current in-memory mock as a safe offline preview.

### Phase B — POS payment records (still no funds)
- Define tenant/business membership and server-enforced roles.
- Add immutable invoice payment-intent and allocation records with integer minor units, currency, invoice reference, idempotency, actor and audit metadata.
- Prevent allocations exceeding the outstanding invoice balance.
- Add partial-payment, cancellation, refund-request and reconciliation exception rules without treating them as completed money movement.

### Phase C — Provider sandbox
- Obtain official merchant onboarding, sandbox access and written capability/settlement details from the provider.
- Implement a server-only adapter. Keep credentials in managed secrets, never in Flutter, browser/PWA, repository, logs or support messages.
- Add signed webhook verification, replay defence, authoritative transaction lookup, timeouts-as-pending, settlement reconciliation and emergency freeze on the server.
- Use provider test accounts only. No live endpoint in this phase.

### Phase D — Production gate
- Written partner contract and confirmation of supported payment/transfer capabilities.
- Afghan legal/regulatory review and any required DAB approvals.
- Independent security review and penetration test.
- Reconciliation, disputes/refunds, incident response, monitoring, support and operational runbooks.
- Explicit production approval and a controlled rollout with server-side kill switch.

## Final assessment

**Current status: SAFE MOCK FOUNDATION + DOCUMENTED ARCHITECTURE; NOT A LIVE PAYMENT GATEWAY OR BANK INTEGRATION.**

The successful Chrome CI proves the checked Flutter/PWA build and automated tests pass at that commit. It does not prove that Supabase is deployed, provider APIs work, a bank is connected, legal approval exists, or real-money processing is safe. Keep all live money movement disabled.


## Phase B implementation started — business tenancy foundation

A new migration, `supabase/migrations/20261204170000_qamvio_business_memberships.sql`, adds:

- `qamvio_businesses` as the tenant/business boundary.
- `qamvio_business_memberships` with the server-side roles `owner`, `admin`, `manager`, `cashier`, `accountant`, and `viewer`.
- RLS that limits business visibility to members and membership visibility to the signed-in member.
- No direct client INSERT/UPDATE/DELETE privileges on either table, preventing a client from self-assigning an owner/admin role or joining an existing business.
- A narrowly scoped `qamvio_create_business(p_name)` RPC that requires Supabase Auth and atomically creates the business plus its first owner membership.

### Important rollout boundary

This is a repository migration only. It has **not** been applied to any Supabase project, and the app's local/offline login is still not linked to Supabase Auth. Do not call this RPC from the Flutter app until identity linking, account recovery, and server-side membership verification are implemented and tested. Invitation flows, membership changes, tenant-scoped POS records, and tenant-scoped payment records remain future work. The migration does not connect a payment provider or enable money movement.

### Required database verification before app integration

- Apply only in a disposable Supabase test project after reviewing the SQL.
- Verify unauthenticated RPC calls fail.
- Verify a newly authenticated user can create a business and receives exactly one owner membership.
- Verify a second user cannot read the business or membership before being added through a future authorized invitation flow.
- Verify authenticated clients cannot INSERT, UPDATE, or DELETE business or membership rows directly.
- Add automated SQL/RLS tests before any production deployment.


## Follow-up: caller-scoped business role authorization

A second migration, `supabase/migrations/20261204173000_qamvio_business_role_check.sql`, adds `qamvio_has_business_role(business_id, allowed_roles)`.

- It derives the user only from `auth.uid()`; callers cannot supply another user ID.
- It returns only whether the current user has one of the requested, allow-listed roles in that business.
- It is read-only, uses a fixed empty search path, and is executable only by authenticated users.
- It does not grant access to invoices or payments by itself. Every future tenant-owned table and Edge Function must still enforce its own business_id predicate and role policy.

### Required authorization test cases

1. Unauthenticated call returns false.
2. User A with owner membership returns true for owner/admin and false for cashier/viewer if those roles are not assigned.
3. User B with membership in Business B cannot pass role checks for Business A.
4. Unknown role names and empty/null role arrays return false.
5. No caller can use this function to inspect another user's membership or change a role.

The two membership migrations and this helper remain unapplied repository SQL until an isolated Supabase test project is provisioned and the tests are run there.


## Additional hardening completed — CI write permission removed

The Chrome PWA workflow now has `contents: read` only. Web scaffold generation and icon branding happen inside the ephemeral GitHub Actions runner and are no longer committed or pushed back to the release branch by the workflow. This removes the workflow's need for repository write access and prevents a build job from silently changing source history.

## Supabase identity-linking design documented

The actual local authentication implementation was inspected. Local accounts and their password/recovery-code wrapped database keys live in Flutter secure storage; Supabase is initialized for encrypted backup, not login. A separate design document now specifies local re-authentication, verified Supabase OTP identity, server-side business binding, device restore, secret-handling prohibitions and test gates:

- `docs/QAMVIO-SUPABASE-AUTH-LINKING-DESIGN.md`

This remains a design, not an implemented login feature. No local password, recovery code or DEK is uploaded. Flutter remains disconnected from the Supabase payment Edge Function until the identity and tenant authorization gates are implemented and tested.
