import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qamvio_pos/features/auth/login_page.dart';

void main() {
  testWidgets('Small screen still offers account creation and restore', (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));
    await tester.pumpAndSettle();
    expect(find.text('QAMVIO POS'), findsOneWidget);
    expect(find.textContaining('Works fully offline'), findsNothing);
    expect(find.textContaining('Deriving your encryption key'), findsNothing);
    expect(find.text('Find my account'), findsWidgets);
    final create = find.text("I'm new - create a new account");
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('Create admin account'), findsWidgets);
    expect(find.text('Find my existing account'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
