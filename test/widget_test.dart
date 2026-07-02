import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_1/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Productivity Manager opens the login screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProductivityManagerApp());
    await tester.pumpAndSettle();

    expect(find.text('Productivity Manager'), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
