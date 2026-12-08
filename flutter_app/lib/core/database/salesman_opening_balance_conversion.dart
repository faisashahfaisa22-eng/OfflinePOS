import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

/// Converts only existing manual loan-given rows; safe to run more than once.
class SalesmanOpeningBalanceConversion {
  static Future<int> apply(Transaction txn,String convertedAt) async {
    final eligible=await txn.query(
      'salesman_loans',
      columns:['id'],
      where:"COALESCE(source,'manual')='manual' AND type='loan'",
    );
    if(eligible.isEmpty) return 0;
    final ids=eligible.map((row)=>row['id'].toString()).toList();
    final changed=await txn.rawUpdate(
      "UPDATE salesman_loans SET source='opening',updated_at=?,sync_state=0 "
      "WHERE COALESCE(source,'manual')='manual' AND type='loan'",
      [convertedAt],
    );
    if(changed>0) {
      await txn.insert('settings',{
        'key':'salesman_opening_conversion_${convertedAt.replaceAll(RegExp(r'[^0-9]'),'')}',
        'value':jsonEncode({'converted_at':convertedAt,'row_ids':ids,'changed_rows':changed}),
        'updated_at':convertedAt,
      },conflictAlgorithm:ConflictAlgorithm.abort);
    }
    return changed;
  }
}
