# QAMVIO Pay — Mock Sandbox Specification

Status: design/build phase only
Mode: **MOCK ONLY — NO REAL MONEY**
Branch: `release/flutter-web-v16`

## Purpose

Provide a safe developer/test workflow for payment screens and transaction lifecycles using synthetic data only. This sandbox is not a bank, wallet, payment gateway, or provider simulator certified by any financial institution.

## Hard safety boundaries

- The mock sandbox must not make HTTP requests to any financial provider.
- It must not accept bank account credentials, card details, OTPs, wallet PINs, or provider API keys.
- It must not read production secrets or production database records.
- It must not create withdrawable balances, redeemable credits, or real settlement instructions.
- Every screen and exported record must say **TEST — NO REAL MONEY**.
- Sandbox mode must fail closed: if mode is missing, malformed, or not explicitly `mock`, payment actions are unavailable.
- No production toggle or remote flag may convert this mock implementation into a live provider.
- Do not add a real provider adapter to the Flutter client.

## Mock transaction contract

The mock service may generate synthetic records with:
- test-only transaction ID (non-provider format)
- synthetic amount and currency
- created timestamp
- status: `draft`, `awaiting_confirmation`, `submitted`, `pending`, `succeeded`, `failed`, `reversed`, or `expired`
- `isTest = true` marker on every record

All values are fictional. A mock `succeeded` state is only a UI/test outcome and is not evidence of a payment.

## Test cases required

1. Reject zero, negative, non-finite, and over-limit amounts.
2. Duplicate idempotency key returns the same mock transaction and does not create a second transaction.
3. A transaction cannot skip required state transitions.
4. A failed, expired, or reversed transaction cannot become succeeded.
5. Emergency freeze blocks creation/submission of new mock transactions.
6. Existing test transactions remain visibly labelled test-only.
7. No network client or provider SDK is called by the mock service.
8. No test path can reach production endpoints or read production credentials.

## Future backend boundary (not implemented by this mock)

A separate server-side service is required for real provider sandbox testing. It must own authentication, authorization, idempotency, transaction limits, provider credentials, signed webhook verification, replay prevention, audit logs, reconciliation, and emergency freeze. Flutter must call only that backend after its security review.

## Exit criteria for a provider sandbox

- Official provider sandbox agreement and documentation.
- Dedicated non-production backend and isolated test database.
- Secrets stored in a server-side secret manager.
- Automated security and integration tests.
- Verified webhook signatures and idempotency.
- Clear user-facing test labels and no route to live endpoints.

## Production gate

Production payments remain disabled until written partner authorization, legal/regulatory approval, independent security review, penetration testing, reconciliation and incident-response readiness, and explicit separate production approval are all complete.
