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


## Afghanistan-specific decision record (confirmed operator country: Afghanistan)

**Live USDT/AFN activity remains blocked pending written regulator/legal confirmation.** The country selection is now recorded, but it is not evidence that QAMVIO or any partner is licensed or that crypto exchange/custody is authorized.

Official Da Afghanistan Bank (DAB) material reviewed for this decision:

- DAB identifies Money Service Providers (MSPs), Foreign Exchange Dealers (FXDs), electronic-money institutions, and payment institutions as regulated non-bank financial institution categories. See [DAB Non-Banking Financial Institutions](https://www.dab.gov.af/non-banking-financial-institutions) and [DAB NBFI Supervision Directorate](https://dab.gov.af/dr/node/5036).
- The published MSP/FXD regulation says it applies to persons providing money services and foreign-exchange dealing in Afghanistan and describes licensing requirements. It also lists activity restrictions, including restrictions on customer deposits and limits on what MSPs/FXDs may do. See [DAB MSP & FXD Regulations](https://dab.gov.af/sites/default/files/2021-09/NBS%20Regulations%20%28English%29%20June%202021Final.pdf).
- DAB's current circulars page lists a circular titled “Continued Cooperation in Closure of Unlicensed Foreign Exchange Dealers and Money Service Providers” (Circular No. 2764, 1446 AH). See [DAB NBFI Circulars](https://dab.gov.af/circulars-non-banking-financial-institutions).

These published materials concern conventional money services, foreign exchange, and payment institutions. They do **not**, by themselves, establish permission for a USDT exchange, crypto custody, or blockchain settlement. The team must obtain written, current confirmation from DAB and qualified Afghanistan counsel on whether the proposed USDT/AFN model is permitted at all, which entity may operate it, and which licenses or approved partners are required. Do not launch, advertise live exchange, accept customer AFN/USDT, or hold customer assets while this remains unresolved.

### Afghanistan release gates

1. Obtain a written legal opinion from qualified Afghanistan counsel describing the exact business model: agency versus principal trading, custody versus non-custodial routing, AFN collection/payout, customer geography, and blockchain networks.
2. Obtain written DAB confirmation or the required written approvals/licenses for each activity. An MSP/FXD license must not be treated as crypto authorization without explicit confirmation.
3. Confirm an approved Afghan bank/payment/EMI/MSP partner will process the exact AFN collection and payout flows and has approved the USDT-related business relationship in writing.
4. Confirm a lawful, approved USDT liquidity/custody provider and permitted network(s); document asset segregation, ownership, redemption, and reconciliation.
5. Approve KYC/AML/CFT, sanctions screening, customer due diligence, transaction limits, source-of-funds checks, suspicious-activity escalation, and record retention with the relevant compliance/legal advisers.
6. Only after gates 1–5, build and test separate production integrations against partner sandboxes. Keep all live routes disabled until separate written production authorization.

### Afghanistan-specific open facts

- QAMVIO's legal registration name, registration number, and registered Afghan address.
- The owner reports that QAMVIO holds a DAB Money Service Provider (MSP) license; its legal-entity match, validity, conditions, and exact permitted activities have not been reviewed or independently verified.
- Written DAB/legal position on USDT exchange and custody (not yet obtained).
- Named Afghan AFN collection/payout partner and written approval (not yet obtained).
- Named USDT custodian/liquidity provider and permitted networks (not yet obtained).
- Whether customers will be served only inside Afghanistan or also abroad.

The 2022 reports of a DAB direction to halt crypto trading and 2024 provincial enforcement reports are additional caution signals, but the precise underlying nationwide order and its current status must be verified directly with DAB and counsel; secondary reporting is not a substitute for an official written determination.


### Operator statement — DAB license reported by owner (not yet verified)

The QAMVIO owner identifies the license as category **2 — Money Service Provider (MSP)**. This is recorded as an owner-provided statement only; the license document, legal entity match, validity, conditions, and exact permitted activities have not yet been reviewed or independently verified. In particular, no evidence has been provided that the MSP license explicitly authorizes USDT/virtual-asset exchange, custody, or blockchain settlement.

Before treating this as a production release gate satisfied, obtain and review the license scope through a secure business/legal review. Do not place the license number, scans, personal identifiers, or other sensitive license details in a public GitHub issue or repository. A money-service or foreign-exchange license must not be assumed to authorize USDT exchange, custody, or blockchain settlement unless the regulator's written permission explicitly says so.


### Follow-up owner statement — USDT activity permission (not independently verified)

The owner now states that QAMVIO is permitted to conduct the proposed USDT activity. This is recorded as an owner-provided assertion, not as independently verified regulatory evidence. The exact written DAB approval/decision, issuing authority, covered legal entity, permitted activities (buy, sell, custody, transfer, and blockchain settlement), networks, customer/geographic scope, conditions, and validity have not been reviewed. Do not treat this release gate as satisfied until qualified counsel reviews the written authorization and confirms that it covers the complete proposed flow. Do not publish the approval document or sensitive identifiers in this repository.


### Follow-up owner statement — written USDT authorization exists (not reviewed)

The owner confirms that QAMVIO has written confirmation/authorization for the proposed USDT activity. This is an owner-reported statement; the document itself has not been inspected, and its issuer, authenticity, addressee/legal-entity match, effective date, validity, conditions, and exact activity scope remain unverified. Record this as **evidence reported by owner — review pending**, not as a completed legal release gate. A qualified Afghanistan legal adviser should securely review the original and confirm that it covers QAMVIO's exact buy/sell, custody (if any), transfer, blockchain settlement, networks, customer types, and geographic scope. Keep the document and identifiers out of public GitHub.


### Follow-up owner statement — authorization reportedly issued specifically to QAMVIO (not reviewed)

The owner clarifies that the written permission is specifically in QAMVIO's name, rather than a generic or third-party permission. This remains an owner-reported statement: the original has not been inspected, authenticated, or reviewed by qualified Afghanistan counsel. The legal entity name on the document, issuer and authority, date, validity, conditions, and exact scope (USDT buy/sell, custody, transfers, blockchain settlement, networks, customer/geographic limits) must be checked securely before this gate can be marked verified. Do not publish the authorization or identifiers in GitHub.


## Partner market scan — 2026-12-06 (public information only)

This is a preliminary desk review, not provider approval, legal advice, or evidence that any provider will onboard QAMVIO. No provider has been contacted by this repository update, and no license or private document was requested or uploaded.

### AFN collection and payout candidates

| Candidate | What public sources establish | What remains unconfirmed | Next step |
|---|---|---|---|
| HesabPay / Zinzir Ltd | DAB's NBFI listing identifies HesabPay as a licensed EMI. Its current gateway documentation describes hosted checkout for AFN, HesabPay wallet, AfPay and international card payments, with server-to-server webhooks. | No public confirmation found that it will process AFN for a USDT exchange, support QAMVIO's exact MSP activity, permit crypto-related merchant flows, or onboard this business model. Its terms prohibit unlicensed money-service activity and sanctions evasion; obtain written compliance approval before any integration. | Ask its business/compliance team whether QAMVIO can be onboarded for the precisely described, legally approved flow; ask for sandbox credentials only after written approval. |
| Refah Payment System | DAB's NBFI listing identifies Refah as a licensed Payment Institution. Its public material describes institutional cash-in, cash-out, transfers, purchases and payouts, with staff-reviewed account onboarding. | No public confirmation found of API/webhook availability for this use case, USDT-related merchant approval, or onboarding of QAMVIO's exact model. | Request institutional onboarding discussion and written approval for AFN collection and payout tied to a separately authorized virtual-asset service. |

Official references:
- DAB NBFI directory: https://dab.gov.af/non-banking-financial-institutions
- HesabPay gateway docs: https://docs.hesab.com/
- HesabPay terms: https://help.hesab.com/public/terms-policy/1
- Refah institutional onboarding: https://payment.rps.af/get-started
- Refah contact: https://www.rps.af/contact

### USDT custody / liquidity candidates

| Candidate | What public sources establish | Eligibility concern | Next step |
|---|---|---|---|
| BitGo | Public materials describe institutional custody and regulated entities in several regions. | Its terms restrict use based on jurisdiction and applicable sanctions/export rules. Public materials reviewed do not confirm that an Afghanistan-organized QAMVIO entity is eligible. Custody and liquidity/trading are distinct services and must each be confirmed. | Ask BitGo institutional sales/compliance in writing whether an Afghanistan-registered MSP with the described authorization can be onboarded for USDT custody, transfers and/or OTC liquidity, and on which networks. |
| Fireblocks | Public materials describe institutional digital-asset infrastructure and stablecoin payment services through program partners. | Fireblocks' payment terms limit service to defined eligible jurisdictions and require onboarding, KYC and a valid program-partner agreement. Afghanistan eligibility was not established in the public material reviewed. Fireblocks infrastructure is not itself proof of an AFN payout rail or liquidity commitment. | Ask Fireblocks and any proposed program partner to confirm Afghanistan eligibility and the precise custody, USDT payout and liquidity scope before technical design. |

Official references:
- BitGo terms: https://www.bitgo.com/legal/bitgo-tech-general-terms-and-conditions-for-services/
- BitGo regulated entities: https://www.bitgo.com/company/licenses/
- Fireblocks payment terms: https://www.fireblocks.com/payment-services-terms-and-conditions
- Fireblocks regulated entities: https://www.fireblocks.com/regulated-entities

### Mandatory partner questionnaire

Obtain written answers from each prospective provider before selecting it:

1. Do you onboard an Afghan-registered legal entity whose activity and authorization are described accurately as QAMVIO's proposed USDT/AFN service?
2. Do your compliance policies permit the exact business model and customer geographies? If not, state the restriction.
3. For AFN providers: can you collect customer AFN and pay out AFN to verified customers for this exact approved business purpose? Which settlement accounts, rails, limits, fees, reversals and service levels apply?
4. For digital-asset providers: do you provide custody, execution/liquidity, or both? Which USDT networks, deposit/withdrawal controls, confirmation rules, limits and fees apply?
5. Will you sign a contract explicitly naming the permitted use case, flows, countries, customer types and responsibilities?
6. Can you provide a sandbox, API documentation, signed webhook specification, reconciliation reports and test credentials after approval?
7. What KYB, beneficial-owner, source-of-funds, compliance, insurance, audit and ongoing-monitoring requirements apply?

### Decision from this scan

- **No partner is selected or approved.**
- HesabPay is the strongest publicly documented AFN gateway lead for an initial inquiry; Refah is a second institutional AFN payout/collection lead.
- BitGo and Fireblocks remain conditional institutional custody/infrastructure inquiries only; Afghanistan onboarding is not confirmed and may be declined.
- A USDT custodian alone does not provide AFN collection/payout. QAMVIO needs both sides contractually approved.
- No production adapter, credentials, live route, customer wallet, or real-funds feature is authorized by this scan. Keep the existing sandbox mock-only.


## Product direction update — global USD card-to-USDT (2026-12-09)

**Owner's requested target market:** customers in any country where the complete card-to-crypto flow is lawful and a regulated provider will onboard QAMVIO; **Afghanistan is the first-priority market**, not an excluded market. This is a target-market requirement, not a claim that global availability or Afghanistan onboarding has been approved.

### Requested customer flow

1. Customer chooses a supported country and completes provider-approved identity, sanctions, age, and risk checks.
2. Customer enters a USD amount and receives a live, expiring quote showing the gross USD charge, card/processing fees, QAMVIO commission, net amount converted, USDT amount, network, and delivery estimate.
3. Customer pays through a PCI-compliant hosted checkout or tokenized card flow operated by an acquiring/payment partner that has explicitly approved crypto purchases and QAMVIO's business model. QAMVIO must not store raw card numbers or CVV.
4. The payment partner confirms cleared/eligible funds through authenticated server-to-server events. Authorization alone, a browser redirect, or a screenshot is not proof of settlement.
5. An approved VASP/liquidity/custody partner executes the USDT purchase and sends USDT to the verified customer wallet on the selected supported network, subject to the provider's finality and compliance controls.
6. QAMVIO records immutable order, payment, fee, commission, provider, network, and blockchain transaction references and issues a receipt only after independently verified settlement.

### Commercial rule requested by owner

- Target QAMVIO commission: **1%**, displayed transparently before customer confirmation.
- The commission must be calculated server-side from the agreed contractual fee basis; do not assume whether it is applied to gross USD, net USD, or USDT value until the acquiring and VASP partners approve the pricing schedule.
- Partner fees, FX conversion, card fees, chargeback reserves, refunds, and network fees must be separately disclosed and reconciled. Never promise a fixed net USDT amount until a firm provider quote is available.
- The USD settlement destination and commission split must be implemented only through a contractually approved marketplace/split-settlement or treasury arrangement. Do not redirect card proceeds to an unrelated company or third party without the acquirer’s written approval.

### Global provider model — no single-provider assumption

- Use a country-eligibility/routing layer: customer country, card issuing country, currency, customer type, and requested USDT network determine whether checkout is available.
- Select a card acquirer/payment facilitator that explicitly accepts crypto on-ramp merchants and can legally onboard QAMVIO's actual operating entity. Ordinary international-card acceptance is not enough.
- Separately select a VASP/OTC liquidity and custody partner that supports the same customer jurisdictions and USDT networks. A card acquirer does not automatically provide USDT liquidity or delivery.
- Maintain an allowlist of approved country + payment method + asset/network combinations. Deny unavailable or restricted combinations before taking payment; never imply “all countries” are currently supported.
- Build provider adapters and reconciliation around signed webhooks, idempotency, double-entry accounting, refunds, chargebacks, fraud controls, and daily settlement matching. Keep all secrets server-side.

### Afghanistan-first release gate

Afghanistan must be evaluated as the first launch market. Before accepting Afghan-issued or Afghanistan-resident customer card payments, obtain written confirmation from qualified Afghanistan counsel and the relevant regulator(s) that QAMVIO's exact model is permitted, and written onboarding approval from both the card/acquiring partner and the VASP/liquidity provider for the Afghan entity, customer geography, USD card collection, USDT purchase, custody/transfer, and selected networks. The reported QAMVIO authorization remains owner-reported until the original is securely reviewed and authenticated; do not publish license or authorization documents in GitHub.

### Other countries

Each additional country requires its own legal and provider eligibility review, including the operator's incorporation/operating jurisdictions, customer residence, card-acquiring rules, virtual-asset rules, sanctions, consumer protection, privacy, tax, and chargeback requirements. The platform should support expansion country-by-country, but must not activate a country merely because a card can technically be charged there.

### Explicitly not enabled

This update is a product requirement and technical planning record only. It does **not** add a live card processor, live USD settlement, USDT wallet, exchange execution, customer deposits, or production credentials. The current mock sandbox stays mock-only. No real-funds route may be enabled until all legal, partner, security, and operational gates are documented and separately approved.


## Provider research — USD card to USDT, global with Afghanistan priority (2026-12-09)

This is a public-documentation screen only. It does not establish that any provider will contract with QAMVIO, onboard an Afghanistan-incorporated operator, permit the proposed merchant model, or approve the required settlement split. Country availability for an individual end-user is distinct from merchant/partner onboarding eligibility.

### Findings from provider documentation

| Provider | Publicly documented capabilities | Afghanistan finding | QAMVIO decision |
|---|---|---|---|
| **Banxa** | Hosted checkout / API handles card payment, KYC/AML, crypto liquidity and delivery to a customer wallet. Its public supported-country list says 180+ countries; supported fiat list includes USD. Its asset/network table lists USDT buy on multiple networks including TRON, Ethereum, Solana, BSC and others, with geographic restrictions. | Afghanistan does not appear in the published supported-country list reviewed. The list is explicitly non-exhaustive and can change, so ask Banxa to confirm in writing rather than infer permanent exclusion. | **First commercial inquiry for broader international coverage**, but do not select until Banxa confirms Afghanistan operator KYB, Afghanistan customer availability, USD Visa/Mastercard, USDT network, merchant use case, settlement destination, and partner commission. |
| **Transak** | Whitelabel API supports card / Apple Pay / Google Pay and manages KYC, compliance, liquidity, payment processing and fraud. Partner documentation says 64+ countries in product overview; coverage must be checked per country/payment method. Partners can configure a custom fee up to 5% on top of Transak's baseline fee, settled through partner payout withdrawals. | Afghanistan was not shown as supported in the public coverage material reviewed. Written confirmation required. | **Strongest documented 1% markup mechanism**, but Whitelabel access has a stated $10,000 one-time integration fee or a volume-commitment alternative (example $1M/month). It is not yet a practical selection without commercial negotiation and Afghanistan approval. |
| **Mercuryo** | Merchant on-ramp documentation says Visa/Mastercard crypto purchases in 61 fiat currencies across 104 countries. | Afghanistan is explicitly listed as unavailable/restricted in its 27 Nov 2026 country table. | **Do not use for Afghanistan customers.** Could only be evaluated for other eligible countries after merchant KYB and QAMVIO entity approval. |
| **MoonPay** | Supports Visa/Mastercard on-ramp in regions where its service is available. | Afghanistan is explicitly listed as unsupported in its 5 Oct 2026 list. | **Do not use for Afghanistan customers.** Other country use requires country and merchant approval. |
| **Ramp Network** | Public docs support Visa/Mastercard purchases for supported crypto assets and list country-specific availability. | Afghanistan does not appear in its current buy/sell supported-country list reviewed. | **Not a confirmed Afghanistan option.** Do not build against it until provider confirms QAMVIO and Afghan customer eligibility. |

### Public source links

- Banxa countries: https://support.banxa.com/en/support/solutions/articles/44002216505-what-countries-are-supported-by-banxa-
- Banxa USD fiat currencies: https://support.banxa.com/en/support/solutions/articles/44002280809-which-fiat-currencies-does-banxa-support-
- Banxa hosted on-ramp: https://docs.banxa.com/products/hosted-checkout/docs/on-ramp-off-ramp/on-ramp-overview
- Banxa supported USDT networks: https://docs.banxa.com/reference/supported-cryptocurrencies-and-blockchains
- Transak coverage: https://transak.com/global-coverage
- Transak Whitelabel API: https://docs.transak.com/integration/api
- Transak partner fee and payout: https://docs.transak.com/guides/managing-partner-payouts-and-configuring-partner-fees
- Transak Whitelabel commercial access: https://docs.transak.com/guides/partner-faqs
- Mercuryo country availability (27 Nov 2026): https://b2bhelp.mercuryo.io/hc/en-gb/articles/39337440748189-In-which-countries-is-the-on-ramp-solution-available
- MoonPay unsupported countries (5 Oct 2026): https://support.moonpay.com/en/articles/380968-moonpay-s-unsupported-countries
- Ramp availability: https://support.rampnetwork.com/en/articles/892048-where-can-i-use-ramp-network
- Ramp card purchase documentation: https://docs.rampnetwork.com/getting-started

### Important product and settlement distinctions

1. An on-ramp provider normally charges the customer's card and delivers crypto to the customer's wallet. That does **not** mean the gross USD card proceeds can be sent directly to an arbitrary company nominated by QAMVIO.
2. QAMVIO's desired “USD goes to partner company, QAMVIO receives 1%” arrangement requires a written merchant/marketplace agreement that explicitly supports the legal funds flow, settlement account ownership, revenue share or partner fee, refunds, chargebacks, reserves, and tax/accounting treatment. Do not promise a direct split until the provider confirms it.
3. Transak's public partner-fee guide documents a configurable percentage markup up to 5% and partner payout withdrawals. This is a possible 1% commission mechanism, but it is not evidence of instant split settlement to a third-party company or approval for QAMVIO's entity/countries.
4. Banxa documents card collection and crypto delivery but the public pages reviewed do not establish a QAMVIO 1% fee share or arbitrary USD payout split. Ask for its partner commercial schedule.
5. USD as a supported fiat currency does not guarantee a Visa/Mastercard purchase in every country, nor does it establish that an Afghan company can be the merchant of record.
6. USDT network selection must be explicit at quote/order time. Never assume TRC20, ERC20 or another network based solely on the token ticker; the provider's current country-specific API response is authoritative.

### Recommended outreach sequence

1. **Banxa — primary global inquiry:** request written KYB pre-assessment for an Afghanistan-incorporated QAMVIO entity; confirm whether Afghan residents and Afghan-issued Visa/Mastercards are accepted; confirm USD card purchases; confirm USDT networks; request partner fee/revenue-share terms and the exact USD settlement/payout model.
2. **Transak — commission-focused inquiry:** request Afghanistan country/merchant eligibility, Whitelabel eligibility and total cost, whether 1% partner markup can be configured for USDT, payout schedule/currency, and whether the USD settlement can legally be directed to the named partner company. Its published Whitelabel price should be treated as a material cost hurdle.
3. **Mercuryo, MoonPay and Ramp — no implementation until written exception/eligibility confirmation:** public availability pages reviewed do not support Afghanistan, and Mercuryo/MoonPay explicitly exclude it.
4. If all providers reject Afghanistan, keep Afghanistan disabled in the app and evaluate only other legally approved customer countries. Do not route Afghan customers through another country, VPN, foreign identity, or false merchant location to bypass restrictions.

### Decision and implementation gate

- No provider is selected, no API key has been issued, and no provider sandbox account has been connected to QAMVIO.
- **No verified provider among those screened currently confirms the full Afghanistan requirement.** Banxa and Transak are the first two providers worth direct written inquiry; this is a shortlist, not an approval.
- Do not create a fake live integration or embed guessed endpoints/credentials. Once a provider confirms onboarding and provides its official sandbox specification, implement that adapter in a separate sandbox-only branch with synthetic transactions and tests.
- The requested 1% fee is technically plausible as a partner markup (Transak documents up to 5%), but the exact settlement and payout mechanism remains unconfirmed.


## Non-custodial affiliate / hosted-widget option — Changelly and alternatives (2026-12-09)

This option is a lower-custody product direction, not an automatic regulatory exemption. QAMVIO would refer the customer to a provider-operated checkout/widget; the provider would perform its own card processing, KYC/AML, quote, and crypto delivery to the customer's wallet. QAMVIO should not receive customer card proceeds, hold customer funds, or control private keys in this model. The provider's contract and the laws applying to QAMVIO's referral/marketing activity still require review.

### Changelly public affiliate/widget findings

- Changelly publishes an Affiliate Widget that can be embedded in a website and configured with a referral ID, selected assets, amount, and an optional destination wallet address. Its example uses an iframe; Flutter integration would need to use a provider-approved URL/SDK inside an appropriately secured WebView, subject to Changelly's technical terms and Android/iOS store rules.
- Changelly's public affiliate page says its RevShare program pays 50% of Changelly's commission for crypto exchanges and **up to 50% of Changelly's commission** for crypto purchases. Its widget page separately advertises **up to 2% of fiat-to-crypto transaction turnover**. These are different descriptions/earning bases; neither guarantees QAMVIO a flat 1% of the customer's gross card payment. Obtain the actual written rate card and contract.
- Changelly's affiliate FAQ states a $30 equivalent minimum payout and USDT payout (ERC20) for the described RevShare program. It also describes a 90-day referral attribution period. Confirm current payout network, timing, attribution, chargeback/reversal rules and legal payee details in the partner agreement before relying on these terms.
- Public widget configuration supports an optional destination address. Do not hard-code a QAMVIO wallet or collect a seed phrase/private key. The customer must verify and control the receiving address, and the selected network must be shown clearly before confirmation.
- Changelly's buy-crypto FAQ says provider availability depends on its underlying fiat providers and that a transaction will not be processed if the customer resides in an unsupported country. The same page lists Afghanistan among the unsupported territories for several underlying providers, including Banxa, MoonPay, Wert and Switchere. Therefore, **Changelly is not confirmed for Afghan-resident customers or Afghan-issued cards** from the public information reviewed. It must provide written country/card/provider confirmation before Afghanistan is enabled.

Official public references:
- Changelly Affiliate Widget and commission description: https://changelly.com/earn/tools/widget
- Changelly Earn / affiliate terms and payout FAQ: https://changelly.com/business/earn
- Changelly buy-crypto country/provider availability FAQ: https://changelly.com/faq/changelly/how-to-buy-crypto/
- Changelly affiliate application: https://changelly.com/earn/statistics

### Alternatives and current screening

| Provider | Public information reviewed | Afghanistan / QAMVIO decision |
|---|---|---|
| **Changelly** | Affiliate widget and RevShare program are publicly documented; up to 2% of F2C turnover is advertised on the widget page, while the Earn page describes a share of provider commission. | Best first affiliate inquiry because a widget and payout terms are publicly described. Afghan customer/card eligibility and QAMVIO partner onboarding are unconfirmed; no activation until written approval. |
| **Transak** | Official partner terms describe a Web Widget/API and allow partners to charge an additional partner fee through the dashboard. | Technically suitable for a hosted widget and a configurable fee, but Afghanistan eligibility and QAMVIO onboarding remain unconfirmed. |
| **Wert** | Provides an embeddable fiat on-ramp and partner sandbox; its official service-availability page marks Afghanistan unavailable for fiat on-ramp. | Do not use for Afghanistan customers unless its official country policy changes and provider confirms eligibility in writing. |
| **Banxa** | Hosted checkout/API handles card payment and crypto delivery; its public country FAQ lists Afghanistan as unsupported. | Do not use for Afghanistan customers based on current published FAQ; ask provider only if there is a formal policy update or a documented exception. |
| **MoonPay** | Changelly's provider FAQ and MoonPay's own unsupported-country list identify Afghanistan as unsupported. | Do not use for Afghanistan customers. |

References:
- Transak partner terms: https://transak.com/partner-terms-of-service
- Transak partner fee setup: https://support.transak.com/en/articles/7845961-how-to-set-the-partner-fee
- Wert service availability: https://docs.wert.io/docs/service-availability
- Banxa / Changelly country availability: https://changelly.com/faq/changelly/how-to-buy-crypto/
- MoonPay unsupported countries: https://support.moonpay.com/en/articles/380968-moonpay-s-unsupported-countries

### Flutter / QAMVIO implementation design — disabled until approval

When a provider approves QAMVIO and supplies official integration instructions:

1. Add an optional **Buy USDT** screen, separate from the offline POS workflows. The screen must clearly say that checkout is operated by the named third-party provider.
2. Use only the provider's official hosted widget URL or SDK and its approved WebView integration method. Do not guess iframe URLs, construct unsupported deep links, or embed an unapproved web page.
3. Pass only documented non-secret parameters, such as the provider-issued referral/partner ID and customer-selected asset/fiat amount. A destination wallet address may be passed only if the provider supports it and the customer explicitly enters and confirms it.
4. Before opening checkout, show the provider name, country availability notice, supported network, estimated fees/commission, wallet-address warning, and a clear external-provider disclosure.
5. Do not request or store seed phrases, private keys, card numbers, CVV, or provider secret keys. Do not treat a WebView success redirect as proof that a purchase settled.
6. Affiliate reporting and commission reconciliation must use provider dashboard/reports or authenticated server-side callbacks if the provider officially supplies them. Never calculate earned commission from a client-side callback.
7. If the provider does not support the customer's country, hide/disable checkout and explain that the service is unavailable. Do not use VPNs, false residency, or a different country selection to bypass restrictions.
8. Keep the feature online-only and optional; all existing offline POS functions must continue working if the widget cannot load or the device has no internet.

### Required written answers before enabling the widget

Ask Changelly (and any alternative) to confirm:

1. Will you onboard QAMVIO as an affiliate/business partner, given its actual legal entity and operating country?
2. Can residents of Afghanistan use the widget, and can Afghan-issued Visa/Mastercard cards be accepted for USD purchases? Which exact underlying provider processes each eligible transaction?
3. Which countries, card-issuing countries, fiat currencies, USDT networks and customer types are eligible today?
4. What is QAMVIO's exact commission rate and basis: gross transaction turnover, provider fee share, net purchase amount, or another basis? Is 1% of gross USD possible in writing?
5. What are the payout currency, network, minimum, schedule, attribution period, reversal/chargeback rules, and tax/reporting requirements?
6. Does the widget permit Flutter Android WebView use and what are the approved domain/app package registration, redirect, callback and security requirements?
7. Does the provider permit QAMVIO to market this service in each target country, and what disclosures, licensing, and app-store restrictions apply?

### Decision

- Changelly is the first affiliate-widget inquiry candidate because its widget and affiliate model are publicly documented.
- **No affiliate provider is approved for Afghanistan at this time.** Public documentation indicates material Afghanistan restrictions among Changelly's underlying providers; this must be resolved directly with Changelly.
- A non-custodial affiliate arrangement reduces QAMVIO's direct custody and payment-processing responsibilities, but it does not automatically remove licensing, marketing, consumer-protection, sanctions, tax, privacy, or app-store obligations.
- Do not add a live Changelly WebView, referral ID, wallet routing, or production button to the release branch until the partner confirms QAMVIO and customer-country eligibility in writing and provides the approved widget specification.
- Until then, keep this as documented research only; no live funds, no production credentials, and no customer-facing claim that Afghan card purchases are available.
