import 'package:flutter_test/flutter_test.dart';
import 'package:qamvio_pos/core/share/report_text.dart';

void main() {
  test('Only outstanding customers contribute to the shared total', () {
    final message = customerLoanSummary([
      {'name': 'احمد', 'balance': 25},
      {'name': 'Paid', 'balance': 0},
      {'name': 'Advance', 'balance': -40},
      {'name': 'سلیم', 'balance': '12.50'},
    ]);
    expect(
      message,
      'QAMVIO POS — Customer Loans\n\nاحمد: 25.00\nسلیم: 12.50\n\nTotal: 37.50',
    );
  });

  test('No WhatsApp message when no money is due', () {
    expect(customerLoanSummary([]), null);
    expect(
      customerLoanSummary([
        {'balance': -5},
        {'balance': 0},
      ]),
      null,
    );
  });

  test('CSV handles multilingual text, quotes, commas and newlines', () {
    expect(
      reportCsv([
        ['Product', 'Value'],
        ['چای, "A"\nB', -10],
      ]),
      '"Product","Value"\r\n"چای, ""A""\nB","-10"',
    );
    expect(csvCell('=1+2'), '"\'=1+2"');
    expect(csvCell(null), '""');
  });
}
