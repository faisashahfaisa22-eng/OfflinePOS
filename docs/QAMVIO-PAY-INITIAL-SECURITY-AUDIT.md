# QAMVIO Pay — Initial Security Audit (No-Money Scope)

Date: 2026-12-04
Branch reviewed: `release/flutter-web-v16`
Reviewed commit: `fc82421feab0287f32911ad89e66b96914c2dc6c`

## Scope and limits

This is an initial repository-level review, not a penetration test, source-code security certification, legal opinion, or production approval. The review covered the repository tree, Flutter dependency manifest, the documented security notes, the Supabase backup SQL, existing workflow inventory, and the payment integration plan.

**No real-money capability was added or enabled by this audit. No provider credentials were requested, stored, or used.**

## Initial observations

### Existing foundations observed

- Flutter app includes `flutter_secure_storage`, SQLCipher-related SQLite packages, `crypto`, `cryptography`, and `supabase_flutter`.
- Local security code exists under `flutter_app/lib/core/security/` (crypto utilities, local authentication, and permissions).
- Supabase backup tables enable Row Level Security and restrict rows using `auth.uid() = user_id`.
- Flutter test files exist for local cryptography and legacy migration.
- The web build workflow runs `flutter analyze` and `flutter test`.

These are useful foundations, but dependency presence and SQL policies alone do not prove the whole application is secure.

### Blocking findings before any live payment

1. **No dedicated payment backend was found in the reviewed repository tree.** The app currently has no verified server-side payment orchestration boundary for provider credentials, transaction authorization, idempotency, webhooks, limits, or reconciliation.
2. **No verified provider sandbox integration was found.** HesabPay, ATOMA/MoMo, banks, and APS must remain disconnected until official sandbox credentials, documentation, agreements, and security review are obtained.
3. **No evidence of production payment controls was established.** MFA/step-up confirmation, transaction signing, device/session risk checks, server-enforced limits, emergency freeze, webhook signature verification, replay protection, and reconciliation require implementation and tests on a trusted backend.
4. **The existing Supabase SQL reviewed here is for cloud backups, not payments.** Its RLS policies must not be treated as a payment ledger or wallet authorization system.
5. **Repository branch protection is not enabled** for the reviewed branch at the time of inspection. Require protected-branch rules, reviews, and status checks before sensitive payment code is merged.
6. **The Android security notes describe expected manifest and release-signing changes, but this audit did not verify the generated Android release manifest or signing configuration.**
7. **The existing CI workflow has broad `contents: write` permission.** Review and reduce workflow permissions to least privilege where possible; build jobs should not receive write access unless a narrowly scoped publishing step needs it.

## Required security design

- Flutter is an untrusted client. It may display payment state and collect user intent; it must never hold provider secrets or decide whether a transfer is authorized.
- A dedicated server-side backend must authenticate users, enforce tenant ownership and role permissions, validate recipient/amount/currency, apply limits, require step-up confirmation, and route only to approved provider sandbox endpoints.
- Provider credentials must live only in a managed server-side secret store. Never put secrets in Dart assets, `.env` files committed to Git, PWA bundles, mobile binaries, logs, or support screenshots.
- Every payment attempt must have a server-generated idempotency key and immutable audit event.
- Treat redirects and client callbacks as untrusted. Verify provider webhooks cryptographically, check timestamps, reject replay, and query provider status server-to-server when the result is uncertain.
- Use explicit states: `draft` → `awaiting_confirmation` → `submitted` → `pending` → `succeeded | failed | reversed | expired`. A timeout remains `pending/unknown` until reconciled; never assume failure or success.
- Emergency freeze must block new payment submissions server-side. It must not falsely report that funds held by a licensed partner have been frozen.
- QAMVIO must not custody customer funds or issue e-money. Any future wallet or transfer service requires a properly licensed partner, written agreements, and Afghan legal/regulatory approval.

## Safe next steps

1. Complete code-level review of local auth, permissions, Supabase initialization, SQL migrations, Android manifest/signing, and workflow permissions.
2. Add an isolated **mock-only** sandbox that generates synthetic transaction IDs and never makes network calls.
3. Add tests for idempotency, invalid amounts, duplicate submissions, ownership/role denial, state transitions, and emergency freeze.
4. Build a dedicated backend with sandbox-only provider adapters and server-side secret management before any real provider integration.
5. Obtain independent security testing, partner certification, legal/regulatory sign-off, and operational reconciliation procedures before production.

## Explicit no-money guarantee for this phase

- No live bank, wallet, MoMo, HesabPay, or APS endpoint.
- No customer deposits, withdrawals, payouts, or transfers.
- No real provider keys or credentials.
- No production wallet balance or stored-value product.
- Sandbox records are synthetic test data only and must be visibly labelled **TEST — NO REAL MONEY**.

## Status

Initial audit and architecture gates documented. This is not a clean security bill of health. Payment production remains **NOT APPROVED**.
