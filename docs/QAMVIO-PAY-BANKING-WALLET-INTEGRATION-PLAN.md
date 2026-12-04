# QAMVIO Pay — Banking, Wallet & Transfer Integration Plan

**Product choice:** Both direct bank transfers and a partner-backed wallet experience.  
**Target market:** Afghanistan first; AFN-first for regulated domestic wallet flows.  
**Status:** Research/specification only. No live payment integration, credentials, partner approval, or money movement has been enabled.

## 1. Product scope

QAMVIO Pay is planned as a payment-orchestration interface, not an unlicensed bank or wallet issuer.

### A. Direct transfer
- Let a verified user select a supported bank or licensed e-money provider.
- Collect beneficiary details, amount, purpose/reference, and explicit confirmation.
- Show fees and limits before confirmation when the partner provides them.
- Submit the transfer through the partner's authenticated server API or hosted/approved flow.
- Show pending/success/failed/reversed states only from authenticated partner responses.
- Provide a receipt and searchable transaction history.

### B. Partner-backed wallet
- Show the user's balance held by the licensed EMI/bank, not a locally invented QAMVIO balance.
- Support cash-in, cash-out, person-to-person transfer, and merchant payments only where the partner contract/API explicitly permits each capability.
- Display partner account identity, available balance, limits, fees, and transaction status.
- QAMVIO must not custody, pool, or promise redemption of customer funds unless the company obtains the exact DAB authorization required.

### C. POS merchant payments
- Accept digital payment for a QAMVIO sale through hosted checkout or an approved collection API.
- Reconcile the confirmed payment to the correct sale using an immutable merchant reference.
- Do not mark a sale paid based only on a browser redirect or client-side success screen.

## 2. Regulatory design guardrails (Afghanistan)

1. DAB's Non-Banking Financial Institutions Regulations distinguish an Electronic Money Institution (EMI), which may issue e-money and provide e-wallet services, from a Payment Institution (PI), which provides agent/acquiring payment services and is not allowed to issue customer e-money.
2. The DAB PI regulation states that PIs must integrate with APS for relevant acquiring/interoperability services and that PIs must not access or hold consumer/participant funds. It also sets audit-trail and record-retention/reporting obligations.
3. The DAB EMI regulation covers e-money services including money transmission. Its published text states e-money denomination is limited to AFN and requires the EMI float to be fully deposited in a customer-beneficiary trust account in the banking system. Confirm the currently effective consolidated rules with DAB and Afghan counsel before launch.
4. Therefore, the safest first product is a technical integration with an existing DAB-licensed bank/EMI/PI under a written agreement. QAMVIO should not independently issue a wallet balance, receive pooled customer funds, act as a money transmitter, or perform cash-in/cash-out as an unlicensed entity.
5. Multi-currency POS bookkeeping (e.g. AFN and USD) is separate from regulated e-money denomination. Do not assume a USD wallet or cross-currency transfer is authorized.

This is a product/engineering assessment, not a legal opinion. Obtain written advice and any required DAB approval before pilot or production.

## 3. Public integration research (4 Dec 2026)

### HesabPay — strongest documented first candidate
- DAB's published EMI list identifies HesabPay (Zinzir Ltd) as licensed EMI No. EMI101005.
- Public developer docs describe hosted checkout for HesabPay wallet, AFN payments, AfPay cards, and international cards, with sandbox and production endpoints.
- Public docs describe signed webhooks / server-to-server payment confirmation and a transaction-check endpoint.
- A public Multi-Vendor Transfer endpoint exists, but it is specifically for distributing marketplace settlement to vendor HesabPay accounts after a payment flow and only when marketplace settlement is enabled. It is not proof of a general-purpose P2P transfer API or bank-account payout API.
- Next step: request merchant/partner onboarding, sandbox credentials, production eligibility, supported payment methods, refund and payout capabilities, transaction limits, fees, settlement timing, KYC requirements, webhook signing details, and written confirmation whether arbitrary wallet-to-wallet transfers and bank withdrawals are supported for this use case.

### ATOMA Pay / MTN MoMo
- DAB's published EMI list identifies ATOMA Pay (Advanced Telecom Operation and Mobility of Afghanistan Pay) as EMI No. EMI101004 and lists MoMo.Business@mtn.com as a contact.
- No public developer API specification for QAMVIO direct transfers was verified in this research.
- Next step: request the official business/merchant API pack, sandbox, supported flows (collection, wallet transfer, bank payout, refund), settlement rules, fees, limits, KYC and production certification requirements.

### APS — national interoperability route
- APS describes itself as Afghanistan's National Electronic Payments Switch, connecting banks, EMIs, PIs and other electronic service providers.
- DAB's PI regulation requires PI integration with APS for the regulated acquiring/interoperability services in scope. APS integration is not an assumption that an ordinary POS software vendor can connect directly.
- Next step: ask APS and the proposed licensed partner which participant/sponsor model applies to QAMVIO, whether a bank/PI must originate transfers, and what technical certification, commercial agreement, and DAB approvals are required.

### Commercial banks
- No public, verified developer API specification for direct retail-account transfers at Azizi Bank, AIB, Pashtany Bank, New Kabul Bank, or Maiwand Bank was established in this research.
- Do not scrape internet banking, automate consumer logins, store bank passwords, or use unofficial endpoints.
- Next step: request each bank's corporate/API banking partnership pack and confirm whether they offer beneficiary validation, account-to-account transfer initiation, transaction status inquiry, webhooks or statement feeds, reversals, idempotency, sandbox, and partner onboarding.

## 4. Recommended partner sequence

1. **HesabPay merchant checkout** for QAMVIO subscription payments and POS sale collection, subject to merchant approval. This is the best documented first integration path.
2. **HesabPay wallet payout / multi-vendor settlement** only for the exact supported contractual use case; do not label it general P2P or bank transfer until provider confirms.
3. **ATOMA Pay / MTN MoMo** after receiving and validating official API documentation and a sandbox agreement.
4. **One sponsor bank + APS route** for direct interbank transfers, after written confirmation of the participant model and regulatory requirements.
5. Add more banks only through a provider adapter layer; never hard-code one bank's behavior into POS sales/accounting logic.

## 5. Target architecture

- Flutter app: beneficiary entry, confirmation, biometric/PIN re-authentication, status and receipt UI only.
- QAMVIO backend: authentication, authorization, partner routing, transaction state machine, idempotency, limits, audit log, webhook verification, reconciliation and notifications.
- Provider adapters: one isolated adapter per bank/EMI/PI; normalize provider-specific statuses and errors.
- Partner rails: bank/EMI APIs and APS through the licensed participant/sponsor relationship.
- Secrets: API keys and signing secrets on the server only; never embed them in Flutter, PWA assets, Git, or local app storage.
- Offline mode: allow drafting a transfer instruction, but never queue an executable money transfer for silent later submission. Require live connectivity and fresh confirmation at the moment of execution.

## 6. Transaction state machine

draft -> awaiting_user_confirmation -> submitted -> pending -> succeeded | failed | reversed | expired

- Generate a unique QAMVIO transaction ID and idempotency key per transfer.
- A timeout is pending/unknown, not failed; query partner status before any retry.
- Verify webhook signature, timestamp/replay protection, amount, currency, beneficiary/reference and partner transaction ID.
- Never trust client redirect parameters as proof of payment.
- Use immutable double-entry ledger records for QAMVIO's accounting mirror; reconcile against partner settlement reports. The ledger is not itself custody or proof that QAMVIO holds funds.
- Record fees separately from principal; preserve original currency and exchange-rate evidence where lawful.

## 7. Security, compliance and customer protection

- Partner performs or contractually allocates KYC/AML/sanctions screening; define responsibility in writing. QAMVIO must not bypass required checks.
- Strong authentication and step-up confirmation for new beneficiaries, high-value transfers and sensitive changes.
- Mask account identifiers in UI and logs; encrypt sensitive data at rest and in transit.
- Rate limits, velocity/fraud rules, device/session risk checks, beneficiary cooling-off where partner policy requires, and staff role controls.
- No raw PIN, OTP, bank password, card security code, or provider secret stored by QAMVIO.
- Clear fees, exchange rates, limits, cancellation/reversal rules, complaint path and provider identity before user confirms.
- Support transaction dispute handling, reconciliation, audit exports, incident response, backups and business continuity.
- Retention and reporting requirements must be confirmed with counsel and the licensed partner; DAB PI rules include long-term transaction audit records.

## 8. Phased delivery plan

### Phase 0 — no-money sandbox foundation
- Inspect existing auth, backend, database migrations, audit logging and deployment secrets.
- Add a provider-neutral payment domain model and mock provider only.
- Add unit tests for state transitions, duplicate requests, timeout recovery, webhook replay, amount/currency mismatch and reversals.
- No real credentials, live money, or production transfer button.

### Phase 1 — subscription/merchant collection
- Integrate HesabPay hosted checkout in sandbox through the backend.
- Verify webhooks and transaction status server-side.
- Reconcile successful collection to a QAMVIO subscription or POS sale.
- Pilot only after provider approval and security review.

### Phase 2 — wallet view and supported payouts
- Only implement balance inquiry, cash-in/out, wallet-to-wallet or vendor settlement if the provider explicitly grants those API scopes and contract terms.
- Do not create a synthetic spendable wallet balance in QAMVIO.

### Phase 3 — direct bank transfer
- Select a sponsor bank/authorized PI and obtain written API, APS participant/sponsor, legal and certification requirements.
- Implement beneficiary validation, transfer initiation, status inquiry, reversal handling and settlement reconciliation in sandbox.
- Production enablement requires partner certification, legal sign-off and operational support readiness.

### Phase 4 — multi-provider rollout
- Add ATOMA Pay and other banks/EMIs through adapters after each partner's API and approval are verified.
- Keep providers feature-flagged by country, currency, account type and user eligibility.

## 9. Release gates (must all pass)

- Signed partner agreement and written scope of permitted services.
- Written legal/compliance review and DAB approvals/permissions where required.
- Provider sandbox and production credentials issued to QAMVIO's backend.
- Threat model, penetration/security review, webhook signature verification and secrets audit.
- Reconciliation, dispute, refund/reversal and customer support processes tested.
- Automated tests and CI green; production feature flags disabled until all approvals are complete.

## 10. Official research links

- DAB — licensed non-bank financial institutions: https://www.dab.gov.af/non-banking-financial-institutions
- DAB — NBFI regulations (EMI and PI rules): https://dab.gov.af/sites/default/files/2021-09/NBS%20Regulations%20%28English%29%20June%202021Final.pdf
- DAB — regulations index: https://dab.gov.af/regulations
- APS — national payment switch: https://aps.gov.af/en
- HesabPay developer docs: https://docs.hesab.com/
- HesabPay create payment session: https://docs.hesab.com/api-reference/create-payment-session/
- HesabPay multi-vendor transfer: https://docs.hesab.com/api-reference/multi-vendor-transfer/
- ATOMA Pay / MoMo: https://www.mtn.com.af/momo/

---
**Implementation status:** This document records research and a safe plan only. No partner has approved QAMVIO, no live API credentials are held, and no real-money transfer capability has been implemented or activated.


## 11. HesabPay hosted-checkout integration details (official docs reviewed 4 Dec 2026)

### Correct first integration: merchant collection only

- Sandbox create-session endpoint: `https://api-sandbox.hesab.com/api/v1/payment/create-session`.
- Production endpoint (DO NOT USE in this phase): `https://api.hesab.com/api/v1/payment/create-session`.
- Authentication: `Authorization: API-KEY <server-side-key>`. The key must exist only in a server-side secret manager/environment, never in Flutter, browser code, PWA assets, Git, logs, or this repository.
- The backend creates a session with 1–20 item lines. Calculate line totals on the backend; each line includes merchant item/order ID, name and price. The documented total limit is 999,999.99 AFN.
- Supply a unique merchant `user_id` (up to 50 characters) to map the checkout back to the QAMVIO order. Persist the returned `session_id`, unchanged checkout `url`, expiry and local order mapping.
- Session expiry is 15 minutes according to the current API reference. Never assume a session is still valid; create a new session only after checking local state and avoiding duplicate orders.
- Redirect the customer to the returned hosted checkout URL. Do not reconstruct or edit its encrypted query string.
- Sandbox allows local/test redirect and webhook hosts under the current docs. Production has HTTPS and verified-domain requirements; verify the then-current domain enforcement rules before any production setup.

### Webhook processing is the payment authority

- Register a backend HTTPS webhook receiver for `payment_success` and `payment_failure` when the provider sandbox account is available.
- Verify the webhook's `signature` and `timestamp` using HesabPay's documented signature-verification flow before trusting any payload.
- The `webhook.validation` challenge with `test: true` is a reachability check only. It contains no payment and must never mark an invoice/order paid or change any balance.
- Match the verified event to the QAMVIO order using the stored merchant reference and provider identifiers; compare amount, currency, receiving account and status. Enforce idempotency so repeated delivery never fulfills an order twice.
- A `payment_failure` notification must not downgrade an order already confirmed paid.
- Acknowledge accepted notifications with HTTP 200. Current docs describe up to five retries after the initial delivery (six total attempts); each retry has a fresh signature and timestamp. Use the stable transaction/order reference for duplicate detection, not signature/timestamp.
- A successful customer browser redirect is not payment proof and must not fulfill an order.

### Transaction reconciliation

- Use the server-side transaction-detail endpoint for reconciliation with the saved HesabPay transaction ID, not the session ID, merchant order reference or RRN.
- A lookup response with `success: true` means the record was found; it does **not** mean the payment succeeded. Inspect the actual transaction status and compare transaction ID, destination/receiving account and received amount to the expected QAMVIO order.
- On timeouts, 503/504, missing fields or unknown status, leave the order pending/unknown and reconcile later. Do not mark paid or retry a charge blindly.
- Refunds are full-amount only in the documented endpoint and require the original receiver's encrypted wallet PIN. There is no refund idempotency key. Do not automate refund retries after an uncertain response; reconcile first. Do not collect or store a raw PIN in QAMVIO.

### Multi-vendor transfer boundary

- Not part of the first QAMVIO POS collection release.
- It is a separate post-payment vendor-distribution action for eligible marketplace accounts, after a verified successful checkout.
- Do not interpret this endpoint as general P2P, arbitrary wallet transfer, or bank-account payout. Obtain written provider confirmation and contractual permission before considering it.

### Official endpoint references

- Overview: https://docs.hesab.com/introduction/overview/
- Create payment session: https://docs.hesab.com/api-reference/create-payment-session/
- Authentication: https://docs.hesab.com/api-reference/authentication/
- Webhooks overview: https://docs.hesab.com/webhooks/overview/
- Check transaction: https://docs.hesab.com/api-reference/check-transaction/
- Check and refund transactions: https://docs.hesab.com/quickstart/check-and-refund-transactions/
- Before you start / sandbox access: https://docs.hesab.com/quickstart/before-you-start/
- Domain verification: https://docs.hesab.com/quickstart/domain-verification/

**Implementation boundary:** These details update the technical specification only. No HesabPay API request, credential, webhook, production endpoint, customer charge, or real-money capability has been configured or activated.
