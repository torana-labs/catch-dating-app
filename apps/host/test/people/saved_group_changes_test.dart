import 'dart:async';

import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_host_app/people/saved_group_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';

void main() {
  testWidgets('a change made while a group saves is kept to save next', (
    tester,
  ) async {
    final commands = _Commands();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...hostPeopleCaptureOverrides(),
          hostSavedGroupCommandsProvider.overrideWithValue(commands),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: hostSavedGroupCapture(),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    final count = find.byKey(const ValueKey('host-group-at-least'));
    Future<void> set(num value) async {
      tester.widget<CatchCountRow>(count).onChanged!(value);
      await tester.pump();
    }

    final before = savedGroupState.atLeast!;
    await set(before + 1);
    await tester.tap(find.text('Save group'));
    await tester.pump();
    await set(before + 2);
    commands.answer.complete(savedGroupState.audience!);
    await pumpFeatureUi(tester);

    expect(tester.widget<CatchCountRow>(count).value, before + 2);
    await tester.tap(find.text('Save group'));
    await pumpFeatureUi(tester);
    expect(commands.saved, [before + 1, before + 2]);
  });
}

class _Commands extends Fake implements HostSavedGroupCommands {
  final answer = Completer<HostSavedAudience>();
  final saved = <int>[];

  @override
  Future<HostSavedAudience> save({
    required String organizerId,
    required String requestId,
    required String name,
    required int atLeast,
    HostSavedAudience? audience,
  }) {
    saved.add(atLeast);
    return answer.future;
  }
}
