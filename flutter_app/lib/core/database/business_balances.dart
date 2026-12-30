import 'package:sqflite_common/sqlite_api.dart';

/// Mirrors Cash Book. Debt-only entries do not represent cash movements.
Future<({double opening, double cash, double salesman})> readBalances(
  DatabaseExecutor db,
) async {
  final row = (await db.rawQuery('''
    SELECT
      COALESCE((SELECT CAST(value AS REAL) FROM settings WHERE key='opening_cash'),0) opening,
      (SELECT COALESCE(SUM(paid-oil-other),0) FROM sales)
      - (SELECT COALESCE(SUM(paid),0) FROM purchases)
      - (SELECT COALESCE(SUM(amount),0) FROM expenses) movement,
      (SELECT COALESCE(SUM(due-recovery),0) FROM sales
        WHERE customer_id IS NULL AND salesman_id IS NOT NULL)
      + (SELECT COALESCE(SUM(CASE WHEN type='payment' THEN -amount ELSE amount END),0)
        FROM salesman_loans WHERE COALESCE(source,'manual') NOT IN ('sale_due','sale_recovery')) salesman
  ''')).single;
  final opening = (row['opening'] as num).toDouble();
  return (
    opening: opening,
    cash: opening + (row['movement'] as num).toDouble(),
    salesman: (row['salesman'] as num).toDouble(),
  );
}
