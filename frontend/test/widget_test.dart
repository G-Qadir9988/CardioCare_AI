// Basic smoke test for CardioCare AI.
//
// This replaces the default Flutter counter-app template (which referenced
// a MyApp class that doesn't exist in this project) with a simple check
// that the app's actual root widget, CardioCareApp, builds without error.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/main.dart';

void main() {
  testWidgets('CardioCareApp builds without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const CardioCareApp());
    await tester.pump();
  });
}