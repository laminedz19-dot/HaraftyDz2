import 'package:flutter_test/flutter_test.dart';
import 'package:haraftydz2/main.dart';

void main() {
  testWidgets('shows the Harafty DZ welcome screen', (tester) async {
    await tester.pumpWidget(const HaraftyApp());
    expect(find.text('حرفتي DZ'), findsOneWidget);
    expect(find.text('يتم تجهيز التطبيق'), findsOneWidget);
  });
}
