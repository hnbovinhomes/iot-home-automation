import 'package:flutter_test/flutter_test.dart';
import 'package:smart_home_iot/main.dart';

void main() {
  testWidgets('SmartHomeApp builds smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartHomeApp());
    expect(find.text('SMART HOME'), findsOneWidget);
  });
}