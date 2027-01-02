import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/messages/event_message_preference_section.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventMessageChannelAccordion extends StatelessWidget {
  const EventMessageChannelAccordion({
    super.key,
    required this.channel,
    required this.summary,
    required this.child,
    this.pending = false,
  });
  final EventMessageChannel channel;
  final String summary;
  final Widget child;
  final bool pending;
  @override
  Widget build(BuildContext context) => CatchFieldLanes.single(
    child: CatchField.control(
      key: ValueKey('messages.${channel.name}.disclosure'),
      title: eventMessageChannelLabel(context, channel),
      emphasis: CatchFieldEmphasis.title,
      body: summary,
      contractExemption:
          'Discloses server-reviewed event permission; channel controllers own exact consent and withdrawal commands.',
      disclosureMode: pending
          ? CatchFieldMode.localExpanded
          : CatchFieldMode.localCollapsed,
      child: child,
    ),
  );
}

/// The sheet's channels while the guest is being looked up.
class EventMessagePreferencesLoadingSection extends StatelessWidget {
  const EventMessagePreferencesLoadingSection({super.key});

  @override
  Widget build(BuildContext context) => CatchSkeleton.content(
    child: CatchStack(
      children: [
        CatchText(
          context.l10n.eventMessagesIntro,
          variant: CatchTextVariant.bodySmall,
        ),
        CatchSection(
          children: [
            for (final channel in EventMessageChannel.values)
              EventMessageChannelAccordion(
                channel: channel,
                summary: context.l10n.eventMessagesNotSet,
                child: const SizedBox.shrink(),
              ),
          ],
        ),
      ],
    ),
  );
}

String eventMessagePermissionLabel(
  BuildContext context,
  EventMessagePermission permission,
) => switch (permission) {
  EventMessagePermission.notSet => context.l10n.eventMessagesNotSet,
  EventMessagePermission.enabled => context.l10n.eventMessagesEnabled,
  EventMessagePermission.disabled => context.l10n.eventMessagesDisabled,
  EventMessagePermission.expired => context.l10n.eventMessagesExpired,
};
