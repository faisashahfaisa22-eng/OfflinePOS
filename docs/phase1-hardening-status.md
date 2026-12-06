# QAMVIO Phase 1 hardening status

Base: `fix/critical-data-integrity-2026-12` at the PR #33 head used when this branch was created.
Target review: PR #33 remains Draft and unmerged. This branch is a stacked, isolated follow-up.

## Implemented in this branch

- Numeric writer validation for purchases, expenses, customer/salesman loans, supplier transactions, capital, stock adjustments, products, medicines, fuel deliveries, fuel shifts and sales. Rejects NaN, Infinity, negative values where prohibited, excessive values and overflowed line totals.
- Database-layer authorization: only Admin can edit an existing sale, restore recycle-bin entries, delete records, permanently delete recycle-bin entries or clear sections. Sales are rejected for Viewer accounts.
- Product edits preserve existing category, barcode, SKU/batch/expiry metadata and unit values where the general Products form does not provide them. Opening-stock changes are applied as a delta against the current database stock inside a transaction rather than using the page's stale stock snapshot.
- Medicine writes require a valid expiry date and preserve existing batch/cost metadata. Sale writes reject malformed or already-expired product expiry dates.
- Fuel shift sale, tank decrement, nozzle meter update and shift insert now run in the same database transaction. Non-admin users cannot alter the opening meter or fuel price; tank stock is checked. Fuel delivery purchase and tank-stock update are in one transaction with a capacity check.
- Fuel delivery/shift UI now displays save errors instead of silently closing after a failed write.
- Legacy Java WebView debugging is disabled.
- Cloud uploads reject known stale pending snapshots; a Supabase migration adds version-time ordering protection and a 20-entry history for `qamvio_flutter_backups`.
- Restore of legacy format-1 plaintext backups is blocked. Before a format-2 restore, a separate encrypted local pre-restore snapshot is saved; it is deliberately not placed in the background upload queue.
- Added unit tests for non-finite, negative, excessive and overflowed numeric values.

## Requires operator action / not yet verified

- The Supabase migration `supabase/migrations/20261206100000_qamvio_flutter_backup_history.sql` is only committed in this branch. It has **not** been applied to Supabase. Review and apply it manually only after the PR is approved.
- H-1 remains open: wrapped key metadata and account role data are still present outside the encrypted backup payload. Do not treat cloud backup format 2 as fully hardened until the envelope format is redesigned and migration compatibility is tested.
- The local pre-restore snapshot is stored separately, but a user-facing rollback/restore flow for that snapshot is not implemented yet.
- Fuel shift and delivery logic has been made transactional in the database layer, but needs integration tests against a fixture database and real UI testing.
- The complete ten-writer integration matrix, Admin/Cashier authorization tests, pharmacy expiry fixture, backup race test, restore snapshot test and stock invariants still need dedicated integration coverage.
- This branch has not been merged or released. Do not apply Supabase SQL or enable live payments as part of this work.

## CI gate

Run Flutter analyze, Flutter tests and release APK build on this branch. A passing workflow is necessary but does not replace the remaining integration and manual verification above.
