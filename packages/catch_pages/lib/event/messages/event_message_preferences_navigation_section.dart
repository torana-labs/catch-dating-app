import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/messages/event_assignment_feature_sheet.dart';
import 'package:catch_pages/event/messages/event_message_preferences_sheet.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Consumer event-detail entry. No identity or preference reads until opened.
class EventMessagePreferencesNavigationSection extends StatelessWidget {
  const EventMessagePreferencesNavigationSection({
    super.key,
    required this.eventId,
  });
  final String eventId;
  @override
  Widget build(BuildContext context) => CatchSection(
    children: [
      CatchLinkRow(
        key: const ValueKey('event.messages.open'),
        title: context.l10n.eventMessagesTitle,
        support: context.l10n.eventMessagesEntryBody,
        onTap: () => showCatchBottomSheet<void>(
          context: context,
          builder: (_) => EventMessagePreferencesSheet(eventId: eventId),
        ),
      ),
      CatchLinkRow(
        key: const ValueKey('event.matching.open'),
        title: context.l10n.eventMatchingTitle,
        support: context.l10n.eventMatchingDisclosure,
        onTap: () => showCatchBottomSheet<void>(
          context: context,
          builder: (_) => EventAssignmentFeatureSheet(eventId: eventId),
        ),
      ),
    ],
  );
}
