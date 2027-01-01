import 'dart:async';

import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/sends/manual_send_handoff.dart';
import 'package:catch_host_app/people/sends/sends_sheets_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

// A manual send opens WhatsApp, then records that the handoff opened. The
// host can close the sheet while WhatsApp is opening; the handoff must still
// be recorded, or the task stays "not opened" though the message went out.
// The sheet is Sends' manual send sheet, wired the way Sends wires it: the
// commands and link controller are read before anything is awaited.

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('a handoff that opens after the sheet closes is still recorded', (
    tester,
  ) async {
    final probe = await _Probe.open(tester);
    await tester.tap(
      find.byKey(const ValueKey('host-manual-send-open-whatsapp')),
    );
    await tester.pump();
    expect(probe.commands.validated, 1);
    expect(probe.launches, isNotEmpty, reason: 'WhatsApp is opening');

    await probe.close();
    probe.launch.complete(true);
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(probe.commands.recorded, 1);
    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
  });

  testWidgets('nothing opens when the sheet closes while the number is '
      'checked', (tester) async {
    final probe = await _Probe.open(tester, holdValidation: true);
    await tester.tap(
      find.byKey(const ValueKey('host-manual-send-open-whatsapp')),
    );
    await tester.pump();
    expect(probe.commands.validated, 1);

    await probe.close();
    probe.commands.validation.complete(_task);
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(probe.launches, isEmpty);
    expect(probe.commands.recorded, 0);
    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
  });

  testWidgets('the sheet offers the next step: open WhatsApp, then say it was '
      'sent', (tester) async {
    final marks = <HostManualSendTaskAction>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: HostManualSendSheet(
            task: _task,
            onOpenWhatsapp: (task, {required stillOpen}) async =>
                _taskWith(HostManualSendTaskStatus.handoffOpened),
            onMark: (_, action) async => marks.add(action),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('I sent this'), findsNothing);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Open WhatsApp'));
    await pumpFeatureUi(tester);
    expect(find.text('Open WhatsApp again'), findsOneWidget);
    expect(find.text('Open WhatsApp'), findsNothing);

    await tester.tap(find.text('I sent this'));
    await tester.pump();
    expect(marks, [HostManualSendTaskAction.hostMarkedSent]);
  });
}

final _task = _taskWith(HostManualSendTaskStatus.queued);

HostManualSendTask _taskWith(HostManualSendTaskStatus status) =>
    HostManualSendTask(
      organizerId: 'organizer-1',
      taskId: 'task-1',
      contactId: 'contact-1',
      displayName: 'Asha Example',
      status: status,
      active: true,
      revision: 1,
      phoneE164: '+919800000001',
      prefillText: 'See you on Saturday!',
      openCount: 0,
      createdAt: DateTime(2026, 11, 26, 9),
      updatedAt: DateTime(2026, 11, 26, 9),
      openedAt: null,
      expiresAt: DateTime(2026, 12, 3, 9),
    );

class _Probe {
  _Probe._(this.tester, this.commands);

  final WidgetTester tester;
  final _Commands commands;
  final launch = Completer<bool>();
  final launches = <Uri>[];
  late final ProviderContainer container;

  static Future<_Probe> open(
    WidgetTester tester, {
    bool holdValidation = false,
  }) async {
    final probe = _Probe._(tester, _Commands(holdValidation: holdValidation));
    probe.container = ProviderContainer(
      overrides: [
        hostAudienceControllerProvider.overrideWithValue(probe.commands),
        externalLinkControllerProvider.overrideWithValue(
          ExternalLinkController((uri, {mode = LaunchMode.platformDefault}) {
            probe.launches.add(uri);
            return probe.launch.future;
          }),
        ),
      ],
    );
    addTearDown(probe.container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: probe.container,
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => HostManualSendSheet(
                task: _task,
                onOpenWhatsapp: (task, {required stillOpen}) =>
                    openHostManualSendHandoff(
                      commands: ref.read(hostAudienceControllerProvider),
                      links: ref.read(externalLinkControllerProvider),
                      task: task,
                      stillOpen: stillOpen,
                      openFailedMessage: 'WhatsApp did not open',
                    ),
                onMark: (_, _) async {},
              ),
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return probe;
  }

  Future<void> close() => tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const SizedBox()),
  );
}

class _Commands extends Fake implements HostAudienceController {
  _Commands({required this.holdValidation});

  final bool holdValidation;
  final validation = Completer<HostManualSendTask>();
  var validated = 0;
  var recorded = 0;

  @override
  Future<HostManualSendTask> validateManualSendTaskLaunch(
    HostManualSendTask task,
  ) {
    validated++;
    return holdValidation ? validation.future : Future.value(task);
  }

  @override
  Future<HostManualSendTask> recordManualHandoffOpened(
    HostManualSendTask task,
  ) async {
    recorded++;
    return task;
  }
}
