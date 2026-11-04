// test/widget_test.dart
// Smoke test untuk Pesantren AI Mobile Application

import 'package:flutter_test/flutter_test.dart';
import 'package:pesantren_ai_mobile/main.dart';

void main() {
  testWidgets('PesantrenAiApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PesantrenAiApp());
    expect(find.byType(PesantrenAiApp), findsOneWidget);
  });
}
