# QAMVIO USDT / AFN sandbox

This is a mock-only test feature. It is not a wallet, exchange, payment processor, deposit/withdrawal service, or settlement system.

## In the app

1. Open **QAMVIO Pay & Banking**.
2. Select **USDT — test only**.
3. Choose **Buy USDT (test)** or **Sell USDT (test)**.
4. Enter a test amount and the AFN amount per 1 USDT that you want to test.
5. Review the estimated AFN amount, then create the test request.

The rate is manually entered by the tester. It is not fetched from a market and must not be treated as a live quote. The UI estimate uses integer minor units to avoid floating-point money calculations.

## Required backend setup

1. Review and manually apply `supabase/migrations/20261206130000_qamvio_usdt_afn_sandbox.sql` after the existing mock transaction table migration.
2. Deploy the updated `supabase/functions/qamvio-pay-sandbox` Edge Function after the schema migration.
3. Keep `PAYMENT_MODE=mock`. The function fails closed when this exact mode is not configured.
4. Test using a disposable QAMVIO cloud account and synthetic amounts.

The Edge Function validates USDT trade direction and bounded AFN rate, scopes records to the authenticated Supabase user, and includes amount, currency, direction and rate in its idempotency request hash.

## Explicit exclusions

- No real USDT is sent, received, stored, or held.
- No AFN is charged, paid, or settled.
- No bank, card, exchange, wallet, QR provider, or external liquidity provider is contacted.
- A successful response is only a synthetic test record and is not proof of payment.
- No Supabase migration or Edge Function deployment is performed by GitHub CI.


CI validation is configured to run Flutter analysis, Flutter tests and a test APK build on the isolated fix branch.
