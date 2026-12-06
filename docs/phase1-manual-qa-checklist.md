# QAMVIO Phase 1 manual QA checklist

Use a disposable test business or a fresh test account. Export a backup before any destructive test. Do not test destructive restore/edit paths against live customer records.

## POS and inventory
- [ ] Create a test product with opening stock, barcode, category and unit.
- [ ] Edit only its name; verify barcode, category, unit and current stock remain unchanged.
- [ ] Change opening quantity; verify stock changes only by the opening-quantity delta.
- [ ] Attempt a sale with quantity above stock; it must be rejected without changing stock or cash.
- [ ] Attempt a duplicate invoice number with different letter casing; it must be rejected.
- [ ] Attempt a discount larger than the sale line total; it must be rejected.
- [ ] Edit a purchase after some of its original stock has been sold; it must be rejected without changing balances.
- [ ] Confirm sale, stock and customer balance agree after a normal sale and payment.

## Pharmacy
- [ ] Create a medicine with a valid future expiry date and batch.
- [ ] Attempt to save an invalid expiry date; it must be rejected.
- [ ] Attempt to sell an expired batch; it must be rejected without changing stock or cash.
- [ ] Edit medicine details and verify existing batch/cost metadata is preserved where the form omits it.

## Fuel
- [ ] Create a tank and nozzle as Admin/Manager.
- [ ] Attempt to set opening litres above tank capacity; it must be rejected.
- [ ] Attempt a stock adjustment linked to a different product/tank; it must be rejected.
- [ ] Attempt a fuel delivery that exceeds remaining tank capacity; it must be rejected.
- [ ] Attempt to edit a fuel delivery after some delivered litres have been sold; it must be rejected.
- [ ] Start two shifts from the same nozzle meter; only the first valid meter update should succeed.
- [ ] Verify a failed fuel shift does not change the tank, nozzle meter, sale or cash ledger.
- [ ] Record a closing with cash-out greater than opening cash plus cash-in; it must be rejected.

## User roles
- [ ] Viewer: all write operations are rejected.
- [ ] Cashier: can perform allowed sales/stock operations, but cannot change product cost or sale price on an existing product.
- [ ] Salesman: can record only their own sales/shifts and can access only customers assigned to them.
- [ ] Manager: can manage normal business records but cannot manage users, owner capital or Admin-only destructive operations.
- [ ] Admin: can perform authorized owner and recovery operations.

## Backup and recovery
- [ ] Create a new encrypted cloud backup while online.
- [ ] Confirm the backup timestamp advances after a newer backup.
- [ ] Restore only into a test device/database after confirming the target data can be replaced.
- [ ] Use the Admin-only rollback action to restore the pre-restore snapshot.
- [ ] Try a wrong password/recovery code; restore must fail and keep the rollback snapshot.
- [ ] Confirm legacy plaintext format-1 backups are refused.
- [ ] Confirm the pre-restore snapshot is not uploaded as a normal pending backup.

## Offline, Android and payments
- [ ] With internet disabled, sign in and complete a test sale; verify local data remains after app restart.
- [ ] Reconnect and verify the normal sync/backup behavior.
- [ ] Confirm the installed Flutter APK package is `com.qamvio.qamvio_pos`; do not replace it with the legacy Java package `com.offlinepos.accounts` without checking the Play Console listing.
- [ ] Verify the legacy WebView opens only bundled assets and opens external HTTP(S) links outside the WebView.
- [ ] Confirm no plaintext emergency backup ZIP is offered by the legacy Android bridge.
- [ ] Payment Hub must remain in Sandbox: test transaction IDs must be clearly marked TEST and no real funds may move.

## Release gate
- [ ] Flutter Analyze, Flutter Tests, APK build, legacy Java shell compile and legacy Android app compile all pass on the final PR head.
- [ ] Supabase migration has been reviewed and explicitly applied by the project owner; do not assume a committed SQL file is already applied.
- [ ] Remaining H-1 (backup key metadata/offline guessing), H-3 (REAL money storage), H-7 (browser multi-tab write races), and the listed integration/report/audit gaps are resolved or formally accepted.
- [ ] PR #33 and PR #34 are reviewed and approved before merge. No release or live-payment activation is implied by passing CI.
