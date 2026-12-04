# QAMVIO Pay — Edge Function mock sandbox

**Status: developer scaffold only — TEST / NO REAL MONEY**

## What is implemented

`supabase/functions/qamvio-pay-sandbox/index.ts` is an authenticated, mock-only Supabase Edge Function. It:

- Requires a valid Supabase user JWT (gateway JWT verification is enabled).
- Fails closed unless the server environment variable `PAYMENT_MODE=mock`.
- Accepts only positive integer minor-unit amounts and AFN/USD test labels.
- Requires a random idempotency key (16–128 characters); only its SHA-256 hash is stored.
- Persists a synthetic test record in `public.qamvio_pay_mock_transactions`.
- Enforces one record per authenticated user + idempotency key in PostgreSQL.
- Returns the existing record for a repeated identical request; returns HTTP 409 if the same key is reused with a different amount/currency.
- Uses user-scoped Row Level Security. Users can only read/insert their own mock rows; no client update/delete policy exists.
- Makes no HTTP request to HesabPay, a bank, APS, or any payment provider.

## Database migration

Apply `supabase/migrations/20261204160000_qamvio_pay_mock_transactions.sql` to a separate development Supabase project. The table stores test metadata only. Its status constraint deliberately permits only `awaiting_confirmation`; it cannot represent a successful/paid state. It is not a financial ledger and does not update sales or wallet balances.

## Safe setup

1. Deploy only to a separate Supabase development project, never the production project.
2. Apply the migration above.
3. Set server-side function secret `PAYMENT_MODE=mock`. Do not add provider keys.
4. Optionally set `QAMVIO_ALLOWED_ORIGIN` to the exact development web origin.
5. Deploy with Supabase CLI: `supabase functions deploy qamvio-pay-sandbox`.
6. Invoke using a valid development user's Supabase access token, a POST JSON body such as `{"amountMinor":12500,"currency":"AFN"}`, and an `Idempotency-Key` header with a random value of at least 16 characters.
7. Confirm the response always contains `testOnly: true`, `TEST — NO REAL MONEY`, and `awaiting_confirmation`.

Do not paste access tokens, API keys, OTPs, or wallet PINs into chat, source code, commits, or issue reports.

## Not enabled

- HesabPay sandbox API calls or webhook handling.
- Bank transfers, wallet funding, cash-out, P2P, or any live provider integration.
- Production endpoints, production credentials, or real-money feature flags.
- Paid sale marking, wallet balances, or settlement.

## Remaining engineering gates

Add server-side rate limiting and immutable audit events; implement exact HesabPay signature verification from its current official specification; verify transactions server-to-server before any sale is marked paid; add replay/duplicate webhook tests; and complete an independent security review. Production remains blocked by partner contracts, DAB/legal approval, penetration testing, reconciliation and incident-response readiness.
