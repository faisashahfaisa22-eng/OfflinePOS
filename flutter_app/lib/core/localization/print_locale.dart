import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'pashto.dart';

Future<pw.ThemeData?> receiptTheme() async {
  if (!usePashto) return null;
  final font =
      pw.Font.ttf(await rootBundle.load('assets/NotoNaskhArabic-Regular.ttf'));
  return pw.ThemeData.withFont(fontFallback: [font]);
}
