import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_entry_page_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_configuration.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The rehearsal entry view, with a single start action and optional editors.
/// The route controller supplies source loading, persistence and navigation.
///
/// The title and the three choices (source, scenario,
/// customise) read in the reading lane; Start rehearsal sits in the dock with
/// the safety line above it, so it stays in reach at every width.
class EventRehearsalEntryScaffold extends StatelessWidget {
  const EventRehearsalEntryScaffold({
    super.key,
    required this.configuration,
    required this.onChooseSource,
    required this.onChooseScenario,
    required this.onCustomise,
    required this.onStart,
    this.isPending = false,
    this.error,
  });

  final EventRehearsalConfiguration configuration;
  final VoidCallback onChooseSource;
  final VoidCallback onChooseScenario;
  final VoidCallback onCustomise;
  final VoidCallback onStart;
  final bool isPending;

  /// Why the event could not be copied or the rehearsal did not start.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: !isPending,
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostEventRehearsalTitle,
          back: const CatchTopBarBack(),
        ),
        body: CatchPageBody.screen(
          lane: CatchPageBodySize.reading,
          child: EventRehearsalEntryPageBody(
            configuration: configuration,
            onChooseSource: () => _whenIdle(onChooseSource),
            onChooseScenario: () => _whenIdle(onChooseScenario),
            onCustomise: () => _whenIdle(onCustomise),
          ),
        ),
        dock: CatchDock(
          header: switch (error) {
            null => CatchText(
              l10n.hostRehearsalSafety,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
              align: TextAlign.center,
            ),
            final error => CatchLocalizedErrorBanner(
              error,
              context: AppErrorContext.event,
            ),
          },
          primary: CatchDockAction(
            label: l10n.hostRehearsalStart,
            loading: isPending,
            onPressed:
                configuration.actorCount < 2 ||
                    configuration.actorCount > 50 ||
                    !configuration.hasValidDuration
                ? null
                : onStart,
          ),
        ),
      ),
    );
  }

  /// While the rehearsal starts, its choices keep their look and wait.
  void _whenIdle(VoidCallback act) {
    if (!isPending) act();
  }
}
