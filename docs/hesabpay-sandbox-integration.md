# QAMVIO + HesabPay sandbox integration

## Scope

This integration creates a HesabPay sandbox hosted AFN checkout session and opens the returned HTTPS checkout URL. The API key is used only by a Supabase Edge Function and is never sent to Flutter or committed to GitHub.

Creating a session does **not** verify payment, mark a POS invoice paid, create a customer balance, settle AFN, or send/receive USDT.

## HesabPay prerequisites

1. A HesabPay merchant account.
2. Access to https://developers-sandbox.hesab.com/.
3. A sandbox API key created in the developer dashboard.
4. Merchant details available and confirmed by HesabPay.

The owner has configured the sandbox API key as a Supabase Edge Function secret. Do not infer provider-side merchant approval from key creation alone; confirm any remaining merchant onboarding requirements in the HesabPay dashboard before treating checkout as ready.

## Server-side configuration

Set these Supabase Edge Function secrets securely in the project dashboard:

- HESABPAY_SANDBOX_ENABLED=true
- HESABPAY_API_KEY=<sandbox API key>

Never put the key in Flutter, app assets, GitHub, SQL migrations, logs, screenshots, or chat. Do not use a production key with this sandbox endpoint.

Deploy only qamvio-hesabpay-sandbox after reviewing the migration and function. Keep JWT verification enabled.

## Implemented API contract

- POST https://api-sandbox.hesab.com/api/v1/payment/create-session
- Authorization: API-KEY <server-side sandbox key>
- Request contains one AFN line item and a QAMVIO order reference in user_id.
- Amount is sent with two decimal places and bounded to AFN 999,999.99.
- Returned checkout URL must use HTTPS and a HesabPay subdomain.
- session_id and expires_at are stored in a server-only table.
- Idempotency hashes prevent accidental duplicate session creation.
- Success/failure redirect URLs are omitted until QAMVIO confirms a public HTTPS domain and configures matching endpoints. The supplied HesabPay quickstart says sandbox domain verification is optional.

## Safe verification

1. Resolve the HesabPay merchant-details-unavailable state.
2. Create a sandbox API key in the HesabPay dashboard.
3. Store it only as a Supabase Edge Function secret.
4. Enable and deploy the sandbox function.
5. Sign in to a disposable QAMVIO cloud test account.
6. Select AFN and create a small sandbox checkout.
7. Confirm the returned URL opens on a HesabPay HTTPS host and the session ID/order reference are returned.
8. Complete only a provider sandbox test if HesabPay supplies test payment instruments.
9. Do not mark an invoice paid based on the redirect. A separately documented and authenticated webhook/status verification flow is required before payment confirmation can be implemented.

## Explicit exclusions

- No production HesabPay endpoint or production API key.
- No live AFN collection, payout, or settlement.
- No USDT custody, transfer, exchange, or liquidity provider.
- No payment confirmation or invoice settlement.
- No production release, migration application, or function deployment is performed by this PR.
