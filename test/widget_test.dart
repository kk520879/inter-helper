import 'package:flutter_test/flutter_test.dart';

import 'package:interview_aid/main.dart';

void main() {
  testWidgets('home screen renders the formal interview entry point',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text("Try the 'Formal Interview' Option!"), findsOneWidget);
    expect(find.text('Formal Interview'), findsOneWidget);
  });
}
