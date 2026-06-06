import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:stego_capture_example/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('smoke: demo loads', (WidgetTester tester) async {
    await tester.pumpWidget(const StegoApp());
    await tester.pumpAndSettle();
    expect(find.textContaining('stego_capture'), findsWidgets);
  });
}
