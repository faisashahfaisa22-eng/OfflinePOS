import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:qamvio_pos/core/database/salesman_opening_balance_conversion.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  test('converts only manual loan rows, records audit, and is idempotent', () async {
    final db=await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    await db.execute(
      'CREATE TABLE salesman_loans('
      'id TEXT PRIMARY KEY,amount REAL NOT NULL,type TEXT NOT NULL,source TEXT,'
      'updated_at TEXT,sync_state INTEGER NOT NULL DEFAULT 0)',
    );
    await db.execute(
      'CREATE TABLE settings(key TEXT PRIMARY KEY,value TEXT,updated_at TEXT NOT NULL)',
    );

    final amounts=[1231904,86200,0,302745,75586,361778];
    for(var i=0;i<amounts.length;i++) {
      await db.insert('salesman_loans',{
        'id':'old-$i',
        'amount':amounts[i],
        'type':'loan',
        'source':i==5?null:'manual',
        'updated_at':'before',
      });
    }
    await db.insert('salesman_loans',{
      'id':'manual-payment',
      'amount':100,
      'type':'payment',
      'source':'manual',
      'updated_at':'before',
    });
    await db.insert('salesman_loans',{
      'id':'invoice-due',
      'amount':500,
      'type':'loan',
      'source':'sale_due',
      'updated_at':'before',
    });
    await db.insert('salesman_loans',{
      'id':'invoice-recovery',
      'amount':50,
      'type':'payment',
      'source':'sale_recovery',
      'updated_at':'before',
    });

    const timestamp='2026-12-08T12:00:00.000Z';
    final changed=await db.transaction(
      (txn)=>SalesmanOpeningBalanceConversion.apply(txn,timestamp),
    );
    expect(changed,6);

    final opening=await db.rawQuery(
      "SELECT COALESCE(SUM(amount),0) total FROM salesman_loans WHERE source='opening'",
    );
    expect((opening.first['total'] as num).toDouble(),2058213);

    final cash=await db.rawQuery(
      "SELECT COALESCE(SUM(CASE WHEN type='payment' THEN amount ELSE -amount END),0) total "
      "FROM salesman_loans WHERE COALESCE(source,'manual') NOT IN ('sale_due','sale_recovery','opening')",
    );
    expect((cash.first['total'] as num).toDouble(),100);

    final automatic=await db.query(
      'salesman_loans',
      where:"source IN ('sale_due','sale_recovery')",
    );
    expect(automatic,hasLength(2));

    final again=await db.transaction(
      (txn)=>SalesmanOpeningBalanceConversion.apply(txn,timestamp),
    );
    expect(again,0);
    final audit=await db.query('settings');
    expect(audit,hasLength(1));
  });
}
