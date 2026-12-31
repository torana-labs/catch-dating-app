import 'dart:io';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _guests = FutureProvider<int>(
  (ref) async => throw StateError('No guests fixture'),
  name: 'guestsProvider',
  retry: (_, _) => null,
);

void main() {
  late final Directory output;
  setUpAll(() => output = Directory.systemTemp.createTempSync('health-'));
  tearDownAll(() => output.deleteSync(recursive: true));

  /// The refusal, or null when the capture was drawn.
  Future<String?> draw(
    WidgetTester tester,
    Widget Function(BuildContext, AsyncValue<int>) screen, {
    bool refuse = true,
    List<Object> overrides = const [],
  }) async {
    try {
      await captureCatchWidget(
        tester,
        id: 'probe',
        themes: const [CaptureTheme.light],
        outputDirectory: output,
        refuseErrorStates: refuse,
        providerOverrides: overrides,
        builder: (_) => Consumer(
          builder: (context, ref, _) => screen(context, ref.watch(_guests)),
        ),
      );
      return null;
    } on TestFailure catch (failure) {
      return failure.message;
    }
  }

  Widget banner(BuildContext context, AsyncValue<int> guests) => guests.hasError
      ? CatchLocalizedErrorBanner(guests.error!)
      : const Text('26 here');

  final namesTheRead = allOf(
    contains('probe'),
    contains('guestsProvider: Bad state: No guests fixture'),
  );

  testWidgets('refuses an error banner and names the read', (tester) async {
    expect(await draw(tester, banner), namesTheRead);
  });

  testWidgets('refuses a failure a screen puts into its own words', (
    tester,
  ) async {
    final refusal = await draw(
      tester,
      (context, guests) => Text(
        guests.hasError
            ? appErrorMessage(guests.error!, l10n: context.l10n)
            : '',
      ),
    );
    expect(refusal, namesTheRead);
  });

  testWidgets('refuses an error state its fixture holds', (tester) async {
    final refusal = await draw(
      tester,
      (_, _) => const CatchErrorState(title: 'Oh', message: 'No'),
      overrides: [_guests.overrideWithValue(const AsyncData(26))],
    );
    expect(refusal, contains('CatchErrorState'));
  });

  testWidgets('draws a healthy screen', (tester) async {
    final refusal = await draw(
      tester,
      banner,
      overrides: [_guests.overrideWithValue(const AsyncData(26))],
    );
    expect(refusal, isNull);
  });

  testWidgets('draws an error when it is not asked to refuse one', (
    tester,
  ) async {
    expect(await draw(tester, banner, refuse: false), isNull);
  });
}
