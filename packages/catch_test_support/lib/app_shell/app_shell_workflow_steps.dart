import 'package:catch_test_support/app_shell/app_shell_test_harness.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter_test/flutter_test.dart';

Future<void> enterOrganizerText(
  String label,
  String text,
  WidgetTester tester,
) async {
  await tester.enterText(find.widgetWithText(CatchField, label), text);
}

Future<void> selectOrganizerCity(WidgetTester tester, String label) async {
  tester.binding.focusManager.primaryFocus?.unfocus();
  await tester.pump();
  final cityDropdownIcon = find.byIcon(Icons.expand_more_rounded);
  await tester.ensureVisible(cityDropdownIcon);
  await tester.tap(cityDropdownIcon);
  await pumpAppShellFrames(tester);
  await tester.tap(find.text(label).hitTestable());
  await pumpAppShellFrames(tester);
}

Future<void> tapCatchButton(WidgetTester tester, String label) async {
  tester.binding.focusManager.primaryFocus?.unfocus();
  await tester.pump();
  final buttonFinder = find.widgetWithText(CatchButton, label);
  await tester.ensureVisible(buttonFinder);
  await tester.tap(buttonFinder);
  await pumpAppShellFrames(tester);
}
