import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _EventsMenuItem { program, defaults, guide, rehearse }

/// The Events tab's three-dot menu, for what is about every event: what a new
/// one starts with, and a practice night. Someone who can't change events
/// gets only the practice.
class HostEventsMenu extends StatelessWidget {
  const HostEventsMenu({
    super.key,
    required this.organizerId,
    required this.canChangeEvents,
    this.onNewProgram,
  });

  final String organizerId;
  final bool canChangeEvents;

  /// Starts a program, while the tab has no Programs section to do it from.
  final VoidCallback? onNewProgram;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchActionMenu<_EventsMenuItem>(
      tooltip: l10n.hostEventsMenu,
      variant: CatchIconActionVariant.plain,
      items: [
        if (onNewProgram != null)
          CatchActionMenuItem<_EventsMenuItem>(
            value: _EventsMenuItem.program,
            label: l10n.hostEventsNewProgram,
            icon: CatchIcons.add,
          ),
        if (canChangeEvents) ...[
          CatchActionMenuItem<_EventsMenuItem>(
            value: _EventsMenuItem.defaults,
            label: l10n.hostEventsMenuDefaults,
            sublabel: l10n.hostEventsMenuDefaultsNote,
            icon: CatchIcons.settings,
          ),
          CatchActionMenuItem<_EventsMenuItem>(
            value: _EventsMenuItem.guide,
            label: l10n.hostEventsMenuGuide,
            sublabel: l10n.hostEventsMenuGuideNote,
            icon: CatchIcons.event,
          ),
        ],
        CatchActionMenuItem<_EventsMenuItem>(
          value: _EventsMenuItem.rehearse,
          label: l10n.hostEventsMenuRehearse,
          sublabel: l10n.hostEventsMenuRehearseNote,
          icon: CatchIcons.play,
        ),
      ],
      onSelected: (item) => switch (item) {
        _EventsMenuItem.program => onNewProgram?.call(),
        _EventsMenuItem.defaults => context.pushNamed(
          Routes.hostOrganizerEventDefaultsScreen.name,
          queryParameters: {'organizerId': organizerId},
        ),
        _EventsMenuItem.guide => context.pushNamed(
          Routes.hostOrganizerLiveGuideScreen.name,
          queryParameters: {'organizerId': organizerId},
        ),
        _EventsMenuItem.rehearse => context.pushNamed(
          Routes.hostEventRehearsalStartScreen.name,
          pathParameters: {'organizerId': organizerId},
          queryParameters: const {'source': 'custom'},
        ),
      },
    );
  }
}
