import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:haraftydz2/app.dart';

void main() {
  testWidgets('shows the branded splash then the setup notice', (tester) async {
    await tester.pumpWidget(const HaraftyApp());

    expect(find.text('برمجة راهم محمد لمين'), findsOneWidget);
    expect(find.text('2026-2027'), findsOneWidget);

    // Complete the splash timer so no asynchronous callback remains pending.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(
      find.text('التطبيق غير جاهز حالياً. يرجى المحاولة لاحقاً أو التواصل مع الدعم.'),
      findsOneWidget,
    );
  });
}
