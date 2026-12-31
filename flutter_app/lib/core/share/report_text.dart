import 'package:qamvio_pos/core/localization/pashto.dart';
// The stored balance already includes opening credit, sales and recoveries.
String? customerLoanSummary(Iterable<Map<String, Object?>> customers) {
  final lines = StringBuffer(posText('QAMVIO POS — Customer Loans\n\n'));
  var cents = 0;
  for (final row in customers) {
    final balance = double.tryParse('${row['balance']}') ?? 0;
    if (!balance.isFinite || balance <= 0) continue;
    final due = (balance * 100).round();
    if (due == 0) continue;
    cents += due;
    lines.writeln("${row['name']}: ${(due / 100).toStringAsFixed(2)}");
  }
  if (cents == 0) return null;
  lines.write(posText('\nTotal: @0', [(cents / 100).toStringAsFixed(2)]));
  return lines.toString();
}

String csvCell(Object? value) {
  var text = value?.toString() ?? '';
  // Treat user-entered spreadsheet formulas as text. Keep numeric amounts numeric.
  if (value is String && RegExp(r'^\s*[=+@-]').hasMatch(text)) {
    text = "'$text";
  }
  return '"${text.replaceAll('"', '""')}"';
}

String reportCsv(Iterable<List<Object?>> rows) =>
    rows.map((row) => row.map(csvCell).join(',')).join('\r\n');
