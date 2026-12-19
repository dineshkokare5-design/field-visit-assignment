import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lib/main.dart';

void main() {
  testWidgets('opens the visit form from the empty state', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const VisitLogApp());
    await tester.pumpAndSettle();
    expect(find.text('No visits logged yet'), findsOneWidget);
    await tester.tap(find.text('Log your first visit'));
    await tester.pumpAndSettle();
    expect(find.text('Log a visit'), findsOneWidget);
    expect(find.text('Shop name'), findsOneWidget);
  });

  test('fake sync fails once and succeeds on retry', () async {
    final service = FakeSyncService();
    final visit = Visit(
      id: 'test-visit',
      shop: 'Corner Shop',
      outcome: 'Visited',
      note: '',
      createdAt: DateTime(2026),
    );

    expect(await service.sync(visit), isFalse);
    expect(await service.sync(visit), isTrue);
  });
}
