// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:desktopapp/auth/login_screen.dart';

void main() {
  testWidgets('Login screen has user and admin tabs', (
    WidgetTester tester,
  ) async {
    // Build our app and trigger a frame.
    // We test the LoginScreen directly to keep the test self-contained.
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    // Verify that our login screen has the correct tabs.
    expect(find.text('User Login'), findsOneWidget);
    expect(find.text('Admin Login'), findsOneWidget);

    // Verify the User login form is visible by default.
    expect(
      find.widgetWithText(ElevatedButton, 'Login as User'),
      findsOneWidget,
    );
    expect(find.widgetWithText(ElevatedButton, 'Login as Admin'), findsNothing);

    // Tap the 'Admin Login' tab.
    await tester.tap(find.text('Admin Login'));
    await tester.pumpAndSettle(); // Wait for tab animation

    // Verify the Admin login form is now visible.
    expect(find.widgetWithText(ElevatedButton, 'Login as User'), findsNothing);
    expect(
      find.widgetWithText(ElevatedButton, 'Login as Admin'),
      findsOneWidget,
    );
  });
}
