# QAMVIO Phase 1 hardening status

Base: `fix/critical-data-integrity-2026-12` at the PR #33 head used when this branch was created.
Target review: PR #33 remains Draft and unmerged. This branch is a stacked, isolated follow-up.

## Implemented in this branch

- Numeric writer validation for purchases, expenses, customers, suppliers, salesmen, customer/salesman loans, supplier transactions, capital, stock adjustments, products, medicines, fuel closings, tanks, nozzles, fuel deliveries, fuel shifts and sales. Rejects NaN, Infinity, negative values where prohibited, excessive values and overflowed totals.
- Database-layer authorization: only Admin can edit an existing sale, restore recycle-bin entries, delete records, permanently delete recycle-bin entries or clear sections. Admin/Manager, stock-capable and sales-capable writer permissions are checked at the database boundary; Salesman sales/customer operations are restricted to their assigned salesman/customer records. Fuel sale internals are private so callers cannot enable the fuel bypass flag.
- Product edits preserve existing category, barcode, SKU/batch/expiry metadata and unit values where the general Products form does not provide them. Opening-stock changes are applied as a delta against the current database stock inside a transaction rather than using the page's stale stock snapshot.
- Medicine writes require a valid expiry date and preserve existing batch/cost metadata. Sale writes reject malformed or already-expired product expiry dates.
- Fuel shift sale, tank decrement, optimistic nozzle-meter update and shift insert now run in the same database transaction. Non-admin users cannot alter the opening meter or fuel price; tank stock is checked. Fuel delivery purchase and tank-stock update are in one transaction with a capacity check. Direct fuel-tank stock adjustments now check tank/product linkage, available stock and capacity; changing a tank's linked product applies opening-stock deltas to both products.
- Fuel delivery/shift UI now displays save errors instead of silently closing after a failed write.
- Legacy Java WebView debugging is disabled; file-URL and universal file-URL access from file pages are disabled, mixed content is blocked, Safe Browsing is enabled where supported, and navigation is restricted to bundled assets or external browser links. The plaintext emergency-pack bridge export was removed from both legacy Java shells because no repository caller used it. The remaining native bridge methods still require a complete method-level/origin audit.
- Added no-secret CI workflows to compile the legacy Java WebView shell and the legacy Android app source without invoking release signing.
- Cloud uploads reject known stale pending snapshots; a Supabase migration adds version-time ordering protection and a 20-entry history for `qamvio_flutter_backups`.
- Restore of legacy format-1 plaintext backups is blocked. Before a format-2 restore, a separate encrypted local pre-restore snapshot is saved; it is deliberately not placed in the background upload queue.
- Added unit tests for non-finite, negative, excessive and overflowed numeric values.
- Added `docs/phase1-manual-qa-checklist.md` covering POS, inventory, pharmacy, fuel, roles, backup/rollback, offline use, Android identity and sandbox payment checks.
- Hardened CI workflows: the Play AAB workflow is manual-only, signing secrets are scoped to the manual signing steps, and Google Play publishing was removed. The laptop web preview is now a manual artifact build and cannot push generated files to `main`.
- Kept the Flutter APK and AAB application ID at `com.qamvio.qamvio_pos`, matching the package generated for the currently tested Flutter APK. The older Java shell uses a different package (`com.offlinepos.accounts`); do not switch identities without confirming the intended Play Console listing and installed app.

## Requires operator action / not yet verified

- The Supabase migration `supabase/migrations/20261206100000_qamvio_flutter_backup_history.sql` is only committed in this branch. It has **not** been applied to Supabase. Review and apply it manually only after the PR is approved.
- H-1 remains open: wrapped key metadata and account role data are still present outside the encrypted backup payload. Do not treat cloud backup format 2 as fully hardened until the envelope format is redesigned and migration compatibility is tested.
- H-3 remains open: financial amounts are still stored in SQLite `REAL` columns. Converting to integer minor units requires a coordinated schema migration, conversion of every read/write/report path, and compatibility tests; it is not safe to do as a blind one-file patch.
- H-6 is improved but still needs validation: role and Salesman-ownership checks now cover the direct business writers, with Admin-only protection for owner capital, historical invoice edits and destructive recycle-bin actions. A full role matrix/integration test suite is still required.
- H-7 remains open: browser IndexedDB multi-tab concurrency and transaction ordering have not yet been hardened with cross-tab locking/version checks.
- H-8 remains partial: the Flutter Android project is generated during CI rather than committed as a reproducible native project. The Flutter APK is a test build, not a Play-ready signed release; the manual AAB build is artifact-only and does not publish.
- The local pre-restore rollback action is implemented in Cloud & Backup, but it still needs a device-level restore/rollback test with valid and invalid credentials.
- The legacy JavaScript bridge is still exposed to the bundled WebView; its remaining methods need a documented allowlist and explicit caller validation before treating the legacy shell as fully hardened.
- Fuel shift and delivery logic has been made transactional in the database layer, but needs integration tests against a fixture database and real UI testing.
- The new fuel capacity, linked-product, and nozzle concurrency invariants also need fixture-database regression tests.
- The complete writer integration matrix, Admin/Manager/Cashier/Salesman authorization tests, pharmacy expiry fixture, backup race test, rollback snapshot test and stock invariants still need dedicated integration coverage.
- This branch has not been merged or released. Do not apply Supabase SQL or enable live payments as part of this work.
- Daily closing/report/WhatsApp reconciliation, historical-edit audit trails, closed-day locks, and full purchase/fuel supplier-account reconciliation are still outside the completed scope.

## CI gate

Run Flutter analyze, Flutter tests and release APK build on this branch. A passing workflow is necessary but does not replace the remaining integration and manual verification above.
