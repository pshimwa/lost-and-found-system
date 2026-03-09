import 'package:app/shared/widgets/status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Status chip renders uppercase status', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: StatusChip(status: 'resolved')),
      ),
    );

    expect(find.text('RESOLVED'), findsOneWidget);
  });
}
