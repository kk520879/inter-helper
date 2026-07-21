import 'package:flutter_test/flutter_test.dart';

import 'package:interview_aid/main.dart';

void main() {
  testWidgets('home screen renders the formal interview entry point',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('点击“正式面试”，开始语音问答练习'), findsOneWidget);
    expect(find.text('正式面试'), findsOneWidget);
  });
}
