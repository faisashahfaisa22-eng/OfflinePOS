# QAMVIO Pay — Edge Function mock sandbox

**Status: developer scaffold only — TEST / NO REAL MONEY**

## What was added

`supabase/functions/qamvio-pay-sandbox/index.ts` is an authenticated, mock-only Supabase Edge Function. It:

- Requires a valid Supabase user JWT (the function config also enables gateway JWT verification).
- Fails closed unless the server environment variable `PAYMENT_MODE=mock`.
- Accepts only positive integer minor-unit amounts and AFN/USD test labels.
- Requires an idempotency key and derives a deterministic synthetic test ID scoped to the authenticated user.
- Returns `awaiting_confirmation` with a persistent-looking test ID, but does not persist a transaction.
- Makes no HTTP request to HesabPay, a bank, APS, or any payment provider.
- Does not read or modify balances, sales, accounts, or a financial ledger.

## Important limitations

This is deliberately not a complete payment backend. Deterministic IDs are only a lightweight duplicate identifier; there is no durable idempotency store, transaction history, rate limiting, audit ledger, reconciliation, webhook receiver, or provider adapter. A successful HTTP response is **not** a successful payment. Do not show this as a paid sale or wallet balance. The function is not yet wired into Flutter UI.

## Safe setup

1. Deploy only to a separate Supabase development project, never the production project.
2. Set server-side function secret `PAYMENT_MODE=mock`. Do not add provider keys.
3. Optionally set `QAMVIO_ALLOWED_ORIGIN` to the exact development web origin. Mobile/server clients still require normal authenticated requests.
4. Deploy with Supabase CLI: `supabase functions deploy qamvio-pay-sandbox`.
5. Invoke using a valid development user's Supabase access token, a POST JSON body such as:
   `{"amountMinor":12500,"currency":"AFN"}`
   and an `Idempotency-Key` header containing a random value of at least 16 characters.
6. Confirm the response always contains `testOnly: true`, `TEST — NO REAL MONEY`, and `awaiting_confirmation`.

Do not paste access tokens, API keys, OTPs, or wallet PINs into chat, source code, commits, or issue reports.

## Not enabled

- HesabPay sandbox API calls or webhook handling.
- Bank transfers, wallet funding, cash-out, P2P, or any live provider integration.
- Production endpoints, production credentials, or real-money feature flags.

## Next engineering gates

Before a real provider sandbox adapter is considered: create a durable server-side transaction store and idempotency constraint; add per-user rate limits and audit events; implement exact HesabPay signature verification from the current official specification; verify transactions server-to-server before any sale is marked paid; add replay/duplicate webhook tests; and complete an independent security review. Production remains separately blocked by partner contracts, DAB/legal approval, penetration testing, reconciliation and incident-response readiness.
