import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_snap_example/main.dart';

void main() {
  for (final (name, page, label) in [
    ('receipt', const TransferPage(), 'Share receipt'),
    ('statement', const StatementPage(), 'Share statement'),
  ]) {
    testWidgets('shares the $name', (tester) async {
      await tester.pumpWidget(ExampleApp(home: page));
      await tester.runAsync(() async {
        await tester.tap(find.text(label));
        for (var i = 0; i < 300 && find.byType(Preview).evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('PNG, 1200 ×'), findsOneWidget);
    });
  }
}
