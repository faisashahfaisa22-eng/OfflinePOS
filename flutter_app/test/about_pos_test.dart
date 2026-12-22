import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qamvio_pos/features/about_pos.dart';

void main() {
  testWidgets('Owner and contact details open on a narrow phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () => showPosAbout(context),
        child: const Text('About'),
      ))),
    ));
    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    expect(find.text('Shah Faisal Safi'), findsOneWidget);
    expect(find.textContaining('faisalsafi273@gmail.com'), findsOneWidget);
    expect(find.textContaining('+93773582350'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
