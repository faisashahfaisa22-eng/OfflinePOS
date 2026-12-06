# QAMVIO USDT / AFN production readiness

## Status

**NOT APPROVED FOR LIVE FUNDS.** This document defines the production design and release gates. The existing `qamvio-pay-sandbox` function and `PAYMENT_MODE=mock` remain mock-only. Do not switch that function to live mode or connect it to customer funds.

A production exchange is not just a UI or a wallet address. QAMVIO must not accept customer AFN, custody USDT, or promise settlement until the operating entity, jurisdictions, licensing, regulated partners, custody model, and compliance controls are independently approved.

## Intended customer journey

### Buy USDT with AFN
1. Customer completes identity verification and risk screening.
2. Customer receives a firm, time-limited quote showing USDT amount, AFN total, fees, network, and expiry.
3. Customer pays AFN using an approved payment provider / licensed money-service partner. The provider confirms cleared funds by a signed server-to-server webhook.
4. The order engine verifies the payment, quote, customer limits, sanctions/risk status, and available USDT liquidity.
5. A licensed virtual-asset provider or approved custodian sends USDT to the verified customer wallet address on the explicitly selected network.
6. QAMVIO records provider references, blockchain transaction hash, confirmations, fees, and final status. A receipt is issued only after verified settlement.

### Sell USDT for AFN
1. Customer completes identity verification and risk screening.
2. Customer receives a firm, time-limited AFN payout quote with fees and expiry.
3. Customer sends USDT to a unique deposit address generated/controlled by the approved custodian/provider, on the selected network.
4. Provider webhook and independent chain monitoring verify the asset, network, amount, destination, confirmations, and risk screening.
5. The order engine confirms the deposit is final and eligible, then requests AFN payout through an approved licensed payment partner.
6. QAMVIO marks the order paid only after a signed payout confirmation and reconciliation. A failed/held payout enters a manual review queue; it must never be silently marked complete.

## Required production architecture

- **Order service:** explicit state machine; immutable order IDs; strict transitions; idempotency keys; expiry and cancellation rules.
- **Quote service:** provider-backed, time-limited buy/sell quotes; spread and fee disclosure; no client-supplied trusted rate.
- **AFN rails:** regulated bank / payment / money-service partner with written approval for the exact flows, geography, customer types, and settlement account.
- **USDT liquidity and custody:** regulated/approved VASP or custodian; explicit chain/network support; segregated customer assets; withdrawal controls and reconciliation.
- **Compliance:** KYC/KYB, sanctions and PEP screening, transaction monitoring, risk scoring, limits, suspicious-activity escalation, record retention, and any applicable Travel Rule controls.
- **Ledger:** append-only double-entry ledger with integer minor units, unique provider references, reversals as compensating entries, daily reconciliation, and no direct balance edits.
- **Webhook security:** signature verification, timestamp/replay protection, allowlisted event types, idempotent processing, secret rotation, and provider-IP controls where supported.
- **Operations:** maker-checker approvals for manual adjustments and high-risk withdrawals; incident response; key management; audit trails; customer support and dispute handling.
- **Security:** threat model, penetration test, access review, least privilege, rate limits, monitoring/alerts, backups and tested recovery.

## Non-negotiable safety controls

- No customer-facing live buy/sell toggle until every release gate below is evidenced and approved.
- No private keys, seed phrases, exchange API secrets, or provider credentials in Flutter, Git, logs, or chat.
- No client-authoritative balances, prices, payment confirmations, or blockchain confirmations.
- Never treat a payment screenshot or client callback as proof of payment.
- Never reuse the sandbox table as the production ledger.
- Never mark an order settled based only on an HTTP 200 from a provider.
- No pooled customer funds in an ordinary company wallet.
- Keep sandbox and production credentials, projects, databases, functions, and webhook endpoints separate.

## Release gates — all required

1. **Operating jurisdiction:** identify the legal entity, where it is incorporated, where its staff operate, and every country/state where customers will be served.
2. **Legal opinion and permissions:** obtain written advice from qualified counsel and all required approvals/registrations for virtual-asset exchange, custody, money transmission, payment services, foreign exchange, consumer protection, and sanctions obligations in every relevant jurisdiction.
3. **Partner due diligence:** signed contracts and written confirmation from the bank/payment provider and VASP/custodian that they permit the exact USDT/AFN buy-and-sell flows and customer geographies.
4. **Compliance program:** approved KYC/KYB, AML/CFT, sanctions, transaction monitoring, escalation, reporting, and recordkeeping procedures with accountable compliance ownership.
5. **Custody and liquidity:** documented asset ownership, segregation, proof/reconciliation of reserves, withdrawal authorization, key management, recovery, and liquidity arrangements.
6. **Technical assurance:** reviewed threat model, independent security assessment, integration tests against partner sandboxes, webhook replay tests, failure/reversal tests, and reconciliation tests.
7. **Operational readiness:** support, disputes/refunds, complaints, incident response, business continuity, and a controlled pilot plan with limits.
8. **Explicit production approval:** named business owner and compliance/security sign-off; a separate deployment approval is required before any production credential or live route is enabled.

## Jurisdiction-specific caution

If the operator or relevant activity is in the United States, FinCEN guidance says a business exchanger of convertible virtual currency can be treated as a money transmitter/MSB, subject to applicable registration, AML, recordkeeping, and reporting requirements; state money-transmitter laws may also apply. This requires counsel to assess the actual entity and flow, not an assumption based on the app's location.

For Afghanistan, Da Afghanistan Bank publishes regulations for Money Service Providers and Foreign Exchange Dealers. Counsel and the regulator must confirm whether the proposed AFN payment, payout, exchange, and virtual-asset activities are permitted and what licenses/partners are required. Do not infer that an ordinary money-service or FX permission authorizes crypto exchange or custody.

## Implementation sequence after gates are evidenced

1. Freeze and retain the mock-only sandbox unchanged.
2. Select the approved payment and custody partners and obtain their integration specifications.
3. Build separate production tables and services for customers, compliance cases, quotes, orders, provider events, ledger entries, deposits, withdrawals, and reconciliation.
4. Implement provider adapters using server-side secrets only, initially against partner sandboxes.
5. Add signed webhook verification, order state machine, double-entry ledger, and daily reconciliation.
6. Run end-to-end tests with partner test credentials and synthetic funds.
7. Complete independent security and compliance review.
8. Enable a limited production pilot only after all release gates and a separate explicit approval.

## Decision record still needed

The following facts are not established in the repository and must not be guessed:
- Legal name and incorporation country of the QAMVIO operating entity.
- Countries/states where the operator and customers will be located.
- Applicable licenses/registrations and legal counsel's written assessment.
- Named bank/AFN payment partner and written approval for USDT-related flows.
- Named VASP/custodian/liquidity partner and approved USDT network(s).
- Custody model (partner custody versus QAMVIO custody).
- Approved KYC/AML provider, policies, limits, fees, and customer support process.

Until these are documented, the production exchange remains disabled and the app must continue to label the existing flow as test-only.
