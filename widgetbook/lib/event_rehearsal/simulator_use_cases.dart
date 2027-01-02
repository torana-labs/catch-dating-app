import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_setup_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_steps_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_commands_row.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_guest_link_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_setup_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_simulator_body.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_steps_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'rehearsal_settings_use_cases.dart'
    show loadRehearsalSettingsPreviewFixture;

const _path = '[P1 product surfaces]/Event Success/Rehearsal run';

@widgetbook.UseCase(
  name: 'Guest link',
  type: EventRehearsalGuestLinkSection,
  path: _path,
)
Widget rehearsalGuestLinkSection(BuildContext context) => _RehearsalPreview(
  builder: (rehearsal) => EventRehearsalGuestLinkSection(
    guestUrl: rehearsal.guestUrl,
    isLoading: false,
    onCopy: () {},
    onShare: () {},
    onRotate: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Run controls',
  type: EventRehearsalRunSection,
  path: _path,
)
Widget rehearsalRunSection(BuildContext context) => _RehearsalPreview(
  builder: (rehearsal) => EventRehearsalRunSection(
    session: rehearsal.session,
    isLoading: false,
    onControl: (_, _) {},
  ),
);

@widgetbook.UseCase(
  name: 'Commands under a section',
  type: EventRehearsalCommandsBody,
  path: _path,
)
Widget rehearsalCommandsBody(BuildContext context) =>
    rehearsalRunSection(context);

@widgetbook.UseCase(
  name: 'Commands, one at work',
  type: EventRehearsalCommandsRow,
  path: _path,
)
Widget rehearsalCommandsRow(BuildContext context) => EventRehearsalCommandsRow(
  busy: false,
  commands: [
    (
      id: 'start',
      label: 'Start',
      variant: CatchButtonVariant.primary,
      onPressed: () {},
    ),
    (
      id: 'next',
      label: 'Next moment',
      variant: CatchButtonVariant.secondary,
      onPressed: () {},
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Setup, before and after the start',
  type: EventRehearsalSetupSection,
  path: _path,
)
Widget rehearsalSetupSection(BuildContext context) => _RehearsalPreview(
  builder: (rehearsal) => EventRehearsalSetupSection(
    session: rehearsal.session,
    onSave: (_, _, _, _) async => true,
  ),
);

@widgetbook.UseCase(
  name: 'Setup in its sheet',
  type: EventRehearsalSetupSheet,
  path: _path,
)
Widget rehearsalSetupSheet(BuildContext context) => ProviderScope(
  child: _RehearsalPreview(
    builder: (rehearsal) => EventRehearsalSetupSheet(
      session: rehearsal.session,
      onSave: (_, _, _, _) async => true,
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Simulator',
  type: EventRehearsalSimulatorBody,
  path: _path,
)
Widget rehearsalSimulatorBody(BuildContext context) => _RehearsalPreview(
  builder: (rehearsal) => EventRehearsalSimulatorBody(
    rehearsal: rehearsal,
    isLoading: false,
    onBehavior: (_, _) {},
    onFault: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'Roster',
  type: EventRehearsalRosterSection,
  path: _path,
)
Widget rehearsalRosterSection(BuildContext context) => _RehearsalPreview(
  builder: (rehearsal) => EventRehearsalRosterSection(rehearsal: rehearsal),
);

@widgetbook.UseCase(
  name: 'List check, missing details and group changes',
  type: EventRehearsalStepsSection,
  path: _path,
)
Widget rehearsalStepsSection(BuildContext context) => ProviderScope(
  overrides: [uidProvider.overrideWith((ref) => Stream.value('host-1'))],
  child: CatchPageBody.sections([
    EventRehearsalStepsSection(rehearsal: practiceStepsRehearsal()),
  ]),
);

@widgetbook.UseCase(
  name: 'Recap',
  type: EventRehearsalRecapSection,
  path: _path,
)
Widget rehearsalRecapSection(BuildContext context) => _RehearsalPreview(
  builder: (rehearsal) => EventRehearsalRecapSection(
    rehearsal: rehearsal,
    isLoading: false,
    onReset: () {},
    onFork: () {},
    onExport: () {},
  ),
);

/// Loads the shared rehearsal fixture once and renders one section from it.
class _RehearsalPreview extends StatelessWidget {
  const _RehearsalPreview({required this.builder});

  final Widget Function(EventRehearsalBootstrap rehearsal) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<EventRehearsalBootstrap>(
    future: loadRehearsalSettingsPreviewFixture(),
    builder: (context, async) {
      if (async.hasError) return Text('Preview unavailable: ${async.error}');
      if (!async.hasData) return const CatchLoadingIndicator();
      return SingleChildScrollView(
        padding: CatchInsets.content,
        child: builder(async.requireData),
      );
    },
  );
}
