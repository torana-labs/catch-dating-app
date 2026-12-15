import 'package:catch_dating_app/contexts/live/domain/event_rehearsal_configuration.dart';
import 'package:catch_dating_app/event_rehearsal/presentation/widgets/event_rehearsal_entry_page_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The rehearsal entry view, with a single start action and optional editors.
/// The route controller supplies source loading, persistence and navigation.
///
/// The practice badge, the title and the three choices (source, scenario,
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
  });

  final EventRehearsalConfiguration configuration;
  final VoidCallback onChooseSource;
  final VoidCallback onChooseScenario;
  final VoidCallback onCustomise;
  final VoidCallback onStart;
  final bool isPending;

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
        bodyScrolls: false,
        body: CatchPageBody.screen(
          lane: CatchPageBodySize.reading,
          child: EventRehearsalEntryPageBody(
            configuration: configuration,
            onChooseSource: isPending ? null : onChooseSource,
            onChooseScenario: isPending ? null : onChooseScenario,
            onCustomise: isPending ? null : onCustomise,
          ),
        ),
        dock: CatchDock(
          header: CatchText(
            l10n.hostRehearsalSafety,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
            align: TextAlign.center,
          ),
          primary: CatchDockAction(
            label: l10n.hostRehearsalStart,
            loading: isPending,
            onPressed:
                isPending ||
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
}
