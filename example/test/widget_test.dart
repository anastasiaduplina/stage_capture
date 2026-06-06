import 'package:flutter_test/flutter_test.dart';

import 'package:stego_capture_example/main.dart';

void main() {
  testWidgets('smoke: app builds', (WidgetTester tester) async {
    await tester.pumpWidget(const StegoApp());
    expect(find.text('stego_capture'), findsOneWidget);
  });
}
