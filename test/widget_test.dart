import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haraftydz2/app.dart';

void main() {
  testWidgets('shows the branded Harafty DZ splash screen', (tester) async {
    await tester.pumpWidget(const HaraftyApp());

    expect(find.text('برمجة راهم محمد لمين'), findsOneWidget);
    expect(find.text('2026-2027'), findsOneWidget);

    // Allow the splash delay to complete so no pending timer remains.
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
