import 'package:flutter_test/flutter_test.dart';
import 'package:haraftydz2/main.dart';

void main() {
  testWidgets('shows the branded Harafty DZ splash screen', (tester) async {
    await tester.pumpWidget(const HaraftyApp());

    expect(find.text('برمجة راهم محمد لمين'), findsOneWidget);
    expect(find.text('2026-2027'), findsOneWidget);
  });
}
