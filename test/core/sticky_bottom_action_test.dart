import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:haraftydz2/core/widgets/sticky_bottom_action.dart';

void main() {
  testWidgets('shows the primary action and invokes its callback', (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: StickyBottomAction(
            label: 'Save',
            onPressed: () => pressed = true,
          ),
        ),
      ),
    );

    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.text('Save'));
    expect(pressed, isTrue);
  });

  testWidgets('disables the action while loading', (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: StickyBottomAction(
            label: 'Saving',
            loading: true,
            onPressed: () => pressed = true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Saving'));
    expect(pressed, isFalse);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
