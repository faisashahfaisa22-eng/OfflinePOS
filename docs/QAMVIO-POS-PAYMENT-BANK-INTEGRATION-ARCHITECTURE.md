# QAMVIO — POS + Payment Gateway + Bank Integration Blueprint

**Approved product direction:** POS + Payment Gateway + Bank Integration  
**Initial market:** Afghanistan  
**Implementation status:** architecture and isolated mock sandbox foundation; no live provider, bank, wallet, or real-money processing is enabled.

## 1. Product definition

QAMVIO is a business operating system with a payment-orchestration layer. It connects a merchant's sale/invoice to a licensed payment provider or bank, receives authenticated transaction status, and reconciles the result back to the correct sale.

QAMVIO is not a bank, deposit taker, e-money issuer, or independent custodian of customer funds. Funds remain with the licensed bank/EMI/payment partner. Any regulated activity must be performed by an authorized partner under a written agreement and any required DAB approval.

## 2. Three product pillars

### A. QAMVIO POS
- Product catalogue, barcode/QR lookup, inventory, purchases, sales, returns and discounts.
- Customer/supplier accounts, credit balances, expenses, cashbook and daily closing.
- AFN/USD business bookkeeping where configured by the merchant.
- Offline-first sale drafting and local encrypted storage.
- Industry profiles: retail, wholesale, pharmacy, restaurant, fuel, services and general trade.
- A sale has one canonical invoice/sale ID; every payment attempt references that sale.

### B. QAMVIO Payment Gateway
- Create a payment request from an existing unpaid/part-paid invoice.
- Hosted checkout / provider QR where the partner supports it.
- Show provider, amount, currency, fees (when supplied), expiry and beneficiary before customer confirmation.
- Receive provider webhook on the server, verify signature/timestamp, then verify the transaction server-to-server.
- Idempotently reconcile the confirmed provider transaction to the invoice.
- Show a receipt and searchable payment history.
- Support partial payments only when the POS accounting model and provider settlement model explicitly support them.
- Refunds are requests against an original confirmed transaction; never collect or store wallet PINs in QAMVIO.

### C. Bank Integration
- Display supported partner banks and services based on a maintained provider capability registry.
- Create a transfer intent: payer, beneficiary, amount, currency, purpose/reference and explicit user confirmation.
- Submit only through a licensed partner's approved server API or hosted flow.
- Track submitted/pending/succeeded/failed/reversed states from authenticated partner evidence.
- Reconcile bank statement/partner reports against QAMVIO transfer references.
- Bank payout, wallet transfer, cash-in/out and P2P are separate capabilities; do not imply a provider supports one because it supports another.

## 3. Users and permissions

| Role | POS | Request payment | Bank transfer | Refund request | Provider/admin setup |
|---|---|---|---|---|---|
| Business owner/admin | Full | Yes | If enabled by partner and policy | Request/approve by policy | Configure business-level settings |
| Manager | Assigned POS access | Optional permission | Optional permission | Request only by default | No secrets or provider credentials |
| Cashier | Sales and receipts | Create checkout for sale | No by default | No | No |
| Accountant | Reports/reconciliation | View | View/reconcile | View | No |
| Customer | Checkout only | Confirm with provider | Partner's own flow | No | No |

Use least privilege. High-risk actions require re-authentication/MFA from the identity provider and an immutable audit event. Do not assume the current local role system is sufficient authorization for money movement.

## 4. Transaction architecture

Flutter POS → QAMVIO application backend → provider adapter → licensed provider/bank

1. Cashier selects an unpaid invoice and chooses an available payment method.
2. Backend validates tenant/business ownership, invoice balance, currency, limits, fees and user permission.
3. Backend creates an immutable payment intent with a unique QAMVIO reference and idempotency key.
4. Provider adapter creates a hosted checkout or approved transfer request.
5. Customer completes authorization directly with the provider/bank.
6. Browser redirect is treated as informational only; it never proves payment.
7. Provider webhook reaches the backend. Backend validates signature and timestamp, checks replay/duplicate delivery and stores the raw event securely with restricted access.
8. Backend fetches transaction status from the provider's server API and compares provider transaction ID, merchant reference, receiver, amount and currency.
9. Only after verified final success does the backend post a payment allocation against the invoice and append ledger/audit entries in one database transaction.
10. Reconciliation jobs compare provider settlement/statement data with QAMVIO records. Differences become exceptions for review, never silent balance changes.

### Transaction state machine

draft → awaiting_customer → submitted → pending → succeeded | failed | expired

pending → reversed and succeeded → reversed are allowed only with authoritative provider evidence and compensating ledger entries. Unknown network timeouts remain pending/unknown; never assume failure and never blindly retry a transfer. Use a new idempotency key only for a genuinely new user-approved transaction.

## 5. Financial data boundaries

- POS invoice, sale, payment attempt, provider transaction and settlement are different records with separate immutable IDs.
- Store money as integer minor units plus currency code; never use floating-point arithmetic for settlement.
- Record the provider's amount/currency exactly; any FX conversion must be explicit and preserve source amount, rate, converted amount, rate timestamp and partner reference.
- Payment allocation must not exceed the unpaid invoice balance unless an explicitly supported overpayment workflow exists.
- Never change a sale to paid from a client event, screenshot, redirect URL, or unverified webhook.
- A reversal/refund appends compensating entries; do not delete or rewrite the original successful payment.
- Offline mode may create a local payment draft only. It cannot claim a payment succeeded, execute a bank transfer, or queue a money movement to run automatically later.

## 6. Provider adapter contract

Each provider is implemented server-side behind a capability-aware adapter. Suggested methods:

- getCapabilities() — collection, hosted checkout, QR, refund, bank payout, wallet transfer, cash-in/out, statement export; each explicitly true/false/unknown.
- createCheckout(paymentIntent) — returns provider session ID, checkout URL and expiry.
- createTransfer(transferIntent) — only for a contractually supported transfer product.
- verifyWebhook(headers, rawBody) — validates provider signature and timestamp.
- getTransaction(providerTransactionId) — authoritative status and transaction details.
- requestRefund(originalProviderTransactionId, amount) — only if partial/full refund is supported; respect provider PIN/auth design without collecting secrets.
- getSettlementReport(period) — partner settlement and statement data where available.

Never expose provider API keys, webhook secrets, bank credentials, wallet PINs, OTPs or signing keys to Flutter, browser, PWA, logs, analytics or GitHub. Use server-side secret storage and key rotation.

## 7. Afghanistan provider onboarding order

1. HesabPay: first candidate for hosted merchant checkout because public docs describe sandbox sessions, hosted payment, webhooks and transaction checking. Obtain merchant onboarding and sandbox credentials directly from HesabPay. Do not infer general wallet-to-wallet or bank payout capability from hosted checkout or marketplace vendor distribution.
2. ATOMA Pay / MTN MoMo: request official business API pack, sandbox and written capability/settlement details.
3. Sponsor bank + APS: seek a formal acquiring/transfer integration and confirm the applicable APS participation and interoperability requirements.
4. Other banks: onboard one by one only after official API documentation, certification, agreement and reconciliation support.

The provider registry must show available, sandbox_only, not_configured or disabled; it must never show a bank as live merely because its name appears in the UI.

## 8. Security and regulatory launch gates

Before any pilot with real funds:
- Written legal advice on QAMVIO's exact role and applicable DAB licensing/approval.
- Executed partner agreement defining funds flow, liability, KYC/AML, disputes, refunds, fees, settlement, data handling and support.
- Partner sandbox certification and production approval.
- Server-side authentication/authorization, MFA/step-up, rate limits, idempotency, replay protection and emergency global/provider/merchant freeze.
- Signed webhook verification and independent transaction status verification.
- Immutable audit trail, daily reconciliation, exception handling and finance sign-off.
- Threat model, secure code review, independent penetration test, incident response and disaster recovery.
- Privacy/data retention review and customer support/dispute process.
- Feature flags default off; production secrets stored only in managed secret storage.

No real-money feature is enabled in the current repository. The existing qamvio-pay-sandbox Edge Function is mock-only, requires PAYMENT_MODE=mock, stores test metadata, and cannot mark a sale paid or represent a successful payment.

## 9. Practical delivery plan

### Phase 0 — safe foundation (current)
- Document architecture, data boundaries, roles, provider capabilities and launch gates.
- Keep current mock transaction endpoint isolated and test-only.
- Build a clearly labelled sandbox screen for internal testing.
- Add tests for idempotency, invalid amounts/currency, emergency freeze and state transitions.

### Phase 1 — POS payment records (no provider)
- Define payment intent and invoice allocation schema.
- Add payment methods: cash, card/manual reference and provider checkout placeholder.
- Build payment history, receipts and daily payment-method reports.
- Prevent double allocation and overpayment; add return/reversal accounting.

### Phase 2 — HesabPay sandbox
- Obtain merchant sandbox account outside chat.
- Store API key in Supabase Edge Function secrets only.
- Implement hosted checkout creation, exact webhook signature verification, transaction lookup, duplicate/replay protection and reconciliation.
- Test expiry, timeout, wrong amount, wrong receiver, duplicate webhook, forged signature and provider outage.
- Keep production disabled.

### Phase 3 — first controlled live partner
- Only after all legal, partner, security and operational gates pass.
- Limited merchant pilot, low limits, manual monitoring and emergency freeze.
- Daily settlement reconciliation and documented incident escalation.

### Phase 4 — bank integrations
- Add sponsor bank/APS adapter and each additional bank only against its official API pack and certification.
- Implement bank transfer initiation and status separately from POS merchant collection.
- Add statements, settlement and exception management.

## 10. Current implementation truth

Implemented in this branch:
- Mock payment service and unit tests.
- Admin-only Flutter QAMVIO Pay hub screen with a clearly labelled in-memory test request panel and emergency sandbox freeze.
- Authenticated mock-only Supabase Edge Function and test-only transaction table/migration.
- Payment integration plan and HesabPay documentation notes.

Not yet implemented or enabled:
- A live provider adapter, real bank API, wallet balance, cash-in/out, P2P, production webhook, payment settlement or real-money transfer.
- A deployed Supabase project/migration or verified production environment.
- Full payment-to-invoice ledger posting and bank reconciliation.

This document is an engineering blueprint, not a legal opinion or promise that any provider has approved QAMVIO.