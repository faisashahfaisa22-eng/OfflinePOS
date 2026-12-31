import 'package:qamvio_pos/core/localization/pashto_controls.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:qamvio_pos/core/localization/app_strings.dart';
import 'package:qamvio_pos/core/localization/language_controller.dart';
import 'package:qamvio_pos/core/localization/pashto.dart';
import 'package:qamvio_pos/core/localization/print_locale.dart';
import 'package:qamvio_pos/core/share/report_text.dart';
import 'package:qamvio_pos/features/auth/login_page.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final language = LanguageController.instance;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await language.load();
  });
  test('Pashto preserves names, numbers, errors and language preference',
      () async {
    await language.setLanguage(AppLanguage.pashto);
    expect((await SharedPreferences.getInstance()).getString('qamvio_language'),
        'pashto');
    await language.load();
    expect(language.strings.direction, TextDirection.rtl);
    expect(posText('Stock'), 'زېرمه');
    expect(posText('Sales / Cash Report'), 'د پلور او نغدو راپور');
    expect(posText('Customer: @0', ['Sales @0']), 'پېرودونکی Sales @0');
    expect(posError(StateError('Insufficient stock for A.')),
        contains('د A لپاره'));
    final message = customerLoanSummary([
      {'name': 'Sale', 'balance': 10.5}
    ])!;
    expect(message, contains('Sale: 10.50'));
    expect(message, contains('ټول 10.50'));
    await language.setLanguage(AppLanguage.english);
    expect(posText('Customer: @0', ['A']), 'Customer: A');
  });
  testWidgets('Pashto login on a narrow screen', (tester) async {
    await language.setLanguage(AppLanguage.pashto);
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('ps'),
      supportedLocales: [Locale('en'), Locale('ps')],
      localizationsDelegates: posDelegates,
      home: LoginPage(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('حساب مې پیدا کړه'), findsWidgets);
    final create = find.text('نوی حساب جوړول');
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('د مدیر حساب جوړول'), findsWidgets);
    expect(Directionality.of(tester.element(find.byType(LoginPage))),
        TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
  test('Create a Pashto receipt using the offline font', () async {
    await language.setLanguage(AppLanguage.pashto);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
        theme: await receiptTheme(),
        textDirection: pw.TextDirection.rtl,
        build: (_) => [pw.Text(posText('Sales / Cash Report'))]));
    expect((await doc.save()).length, greaterThan(1000));
  });
}
