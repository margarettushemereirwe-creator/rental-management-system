// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mrms/main.dart';

void main() {
  testWidgets('App loads with Firebase initialized', (WidgetTester tester) async {
    // Build our app with Firebase initialized and trigger a frame.
    await tester.pumpWidget(const MyApp(
      firebaseInitialized: true,
    ));

    // Verify that the app loads (check for MaterialApp or router)
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets('App shows error screen when Firebase not initialized', (WidgetTester tester) async {
    // Build our app with Firebase not initialized
    await tester.pumpWidget(const MyApp(
      firebaseInitialized: false,
      firebaseError: 'Firebase configuration error',
    ));

    // Verify that error screen is shown
    expect(find.text('Firebase Configuration Error'), findsOneWidget);
  });
}
