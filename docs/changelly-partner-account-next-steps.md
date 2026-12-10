# QAMVIO — Changelly partner account follow-up

**Status: partner onboarding / tool discovery only. No live payment integration is approved.**

## Account state observed by the QAMVIO owner

On 2026-12-10, the owner shared screenshots of the Changelly Earn > Affiliate Tools page. The account shows an existing tool named **API** and a **Referral Link** selection in the Add Tool form. The screenshots do not show an Affiliate Widget or Fiat-on-ramp Widget already created. The tool selector was not visibly expanded far enough to confirm all available choices.

Do not publish the owner's personal referral identifier in this repository. Do not create an arbitrary tool or assume that an API tool is a fiat card-purchase integration.

## What the official Changelly documentation says

1. Changelly's affiliate FAQ says its RevShare tools include referral links, buttons, widgets, and fiat-on-ramp widgets. The FAQ's widget setup instructions say to join the RevShare program, complete the survey, then select the Affiliate Widget in the tools list and create/name it.
2. The Affiliate Widget page describes fiat-to-crypto purchases and crypto-to-crypto exchanges, and advertises up to 2% of fiat-to-crypto turnover as affiliate earnings. The exact QAMVIO rate, attribution, reversals, payout schedule and payout network must be confirmed in the current partner agreement.
3. Changelly's public Earn overview distinguishes Widget/Referral Link from the Exchange API. It describes the ordinary Exchange API as crypto-to-crypto, with a configurable extra fee generally between 0.1% and 1% in that overview. A separate API FAQ describes an extra-fee range of 0.1%–5%. These public descriptions are not a promise that the API supports USD card purchases or that QAMVIO will be approved for any particular fee.
4. Changelly's Widget page directs partnership/commission questions to pro@changelly.com. API partner key and technical questions are also directed to that address.

## Correct next step for QAMVIO

1. In Changelly Earn, check whether the account can enroll in **RevShare** and complete any required survey.
2. After RevShare enrollment, check the tool selector for **Affiliate Widget** and **Fiat-on-ramp Widget**. Do not create a tool until the available type and its settings are understood.
3. Email **pro@changelly.com** asking Changelly to confirm:
   - QAMVIO business/affiliate onboarding eligibility for an Afghanistan-operated entity;
   - Afghan resident and Afghan-issued Visa/Mastercard eligibility for USD-to-USDT purchases;
   - whether the Affiliate Widget or Fiat-on-ramp Widget is available to this account;
   - the exact commission basis and whether a 1% gross-purchase commission can be agreed in writing;
   - supported USDT networks, payout currency/network/minimum/schedule, attribution and reversals;
   - permission and official instructions for Flutter Android WebView use.
4. Keep Afghanistan checkout disabled until Changelly and qualified counsel confirm the exact customer-country, card, legal and partner eligibility in writing.

## Implementation boundary

- The existing QAMVIO payment sandbox remains mock-only.
- Do not add a live WebView, guessed iframe URL, API secret, wallet destination, or live card-payment route.
- Changelly's Exchange API must not be treated as a Visa/Mastercard fiat on-ramp unless Changelly supplies a separate approved fiat integration specification.
- If Changelly approves a hosted widget, implement only its official documented integration in a separate sandbox/test branch first. The customer must control and confirm their own receiving wallet and network.

## Official Changelly references

- Affiliate Widget and widget FAQ: https://changelly.com/earn/tools/widget
- Affiliate Tools FAQ: https://changelly.com/en-gb/earn/tools
- Changelly Business / Earn: https://changelly.com/business/earn
- Exchange API partner FAQ: https://changelly.com/faq/tr/business/api/
- API documentation: https://docs.changelly.com/v2/
