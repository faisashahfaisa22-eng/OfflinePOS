# QAMVIO All-Business Product Growth Roadmap

**Audience:** General-purpose POS for retail shops, wholesalers, pharmacies, restaurants, fuel businesses, and service businesses.  
**Product direction:** Professional, modern, fast, mobile-friendly, multilingual, and offline-first.

## Product principles

1. Keep checkout, stock updates, and account balances reliable before adding optional features.
2. Preserve offline-first operation; internet-only features must never block local sales.
3. Reuse existing modules and calculations instead of creating duplicate screens or financial formulas.
4. Make industry-specific tools optional modules so a general shop is not burdened with pharmacy or fuel workflows.
5. Keep the interface responsive, accessible, and consistent across phone, tablet, and desktop.
6. Ship one small phase at a time, with database migration, tests, and a successful build before moving on.

## Existing foundation to preserve

The current Flutter app already contains dashboard summaries and analytics, products/inventory, sales, purchases, expenses, customers/parties, reports, cloud/backup, role-based navigation, pharmacy and fuel modules, and English/Pashto/Dari/Urdu language support. Improve these foundations rather than duplicating them.

## Prioritized delivery plan

### Phase 0 — Baseline and safety (first)
- Record the current release branch and CI baseline.
- Map existing screens, database tables, localization keys, invoice/print flows, and permissions.
- Identify schema/version migration conventions and test coverage.
- Do not change financial calculations or existing database records during this audit.
- Acceptance: current build remains green; each proposed feature has an owner screen, data model, permissions, translations, and tests identified.

### Phase 1 — Professional first impression
- Consistent modern design tokens: spacing, typography, cards, status colors, empty states, and loading/error states.
- Business profile setup: business name, logo, address, phone, currency, and invoice footer.
- Branded invoice/receipt preview and print/share experience, reusing existing PDF/printing and QR capabilities where present.
- Acceptance: existing invoice totals remain unchanged; receipt is readable on mobile and paper; all four supported languages have labels.

### Phase 2 — Customer retention
- Optional customer loyalty points and reward rules.
- Customer purchase history, tier/status, and reward redemption audit trail.
- Clear opt-in controls and permission checks; never silently apply a reward.
- Acceptance: points are calculated from completed sales only, returns reverse eligible points, and redemption is recorded atomically with the sale.

### Phase 3 — Inventory confidence
- Batch/lot and expiry tracking as an optional inventory capability.
- Expiry and near-expiry alerts; stock adjustment history.
- Barcode/quick product lookup improvements.
- Acceptance: existing products continue working without batch data; stock quantities reconcile after sale, return, damage, and adjustment.

### Phase 4 — Multi-currency and business controls
- Configurable base currency plus transaction currency and explicit exchange rate.
- Separate cash/bank balances by currency; historical rates remain attached to transactions.
- Daily cash closing and discrepancy review, only where not already supported.
- Acceptance: no mixing currencies in totals; reports disclose conversion basis; old records remain readable.

### Phase 5 — Business intelligence
- Actionable dashboard insights: margin trend, slow-moving stock, low stock, customer dues, supplier dues, and unusual expense changes.
- Export/share owner summary.
- Any AI-generated suggestion must be labeled as a suggestion and must not write transactions or change prices automatically.
- Acceptance: insights use verified local data, show their date range, and remain available offline where possible.

### Phase 6 — Industry packs and growth
- Optional packs for pharmacy, fuel, restaurant, wholesale, and service businesses.
- Role templates, staff activity audit, onboarding tips, and demo/sample workspace.
- Subscription/plan controls only after core product value and data portability are reliable.

## Safe implementation workflow

For every phase:
1. Inspect the current implementation and database schema before coding.
2. Write a short feature specification and migration plan.
3. Implement the smallest vertical slice; avoid unrelated refactors.
4. Add/update unit, database, and widget tests.
5. Run formatter, analyzer, tests, and the relevant GitHub Actions workflow.
6. Review changed files and migration compatibility.
7. Deploy only after CI succeeds; verify the deployed app separately.
8. Keep a rollback path and never delete or rewrite existing user data.

## First implementation slice

Start with **Phase 0** and then **Phase 1 business profile + branded receipt**. Before changing schema, inspect the existing settings, business profile, invoice, PDF, and print implementations to avoid duplicating capabilities. Do not start loyalty, expiry, or multi-currency database changes until their transaction and migration design is reviewed.
