import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// New message: who it is from, the event and who of its guests gets it, then
/// the message.
class HostComposeBody extends StatelessWidget {
  const HostComposeBody({
    super.key,
    required this.state,
    required this.organizerName,
    required this.audience,
    required this.message,
    required this.onAudience,
    required this.onEvent,
    required this.onRetry,
    this.onTemplate,
    this.onCreateEvent,
    this.sending = false,
  });

  final HostComposeState state;
  final String organizerName;
  final HostComposeAudience audience;

  /// The message being written.
  final TextEditingController message;
  final ValueChanged<HostComposeAudience> onAudience;
  final ValueChanged<Event> onEvent;
  final VoidCallback onRetry;

  /// Adds a ready text to the message.
  final ValueChanged<HostComposeTemplate>? onTemplate;

  /// Opens New event; null when the host may not create events.
  final VoidCallback? onCreateEvent;
  final bool sending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final create = onCreateEvent;
    return CatchDataBody<HostComposeState>(
      lane: CatchPageBodySize.reading,
      header: CatchStack(
        gap: CatchStackGap.g4,
        children: [
          CatchText(
            l10n.hostPeopleComposeFrom(name: organizerName),
            variant: CatchTextVariant.labelKicker,
            tone: CatchTextTone.secondary,
          ),
          CatchText(
            l10n.hostPeopleComposeTitle,
            variant: CatchTextVariant.pageTitle,
          ),
        ],
      ),
      data: switch (state.status) {
        HostComposeStatus.loading => const CatchData.loading(),
        HostComposeStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostPeopleComposeErrorTitle,
            message: l10n.hostPeopleComposeErrorBody,
            retryLabel: l10n.hostPeopleRetry,
            onRetry: onRetry,
          ),
        ),
        HostComposeStatus.noEvent => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.event,
            title: l10n.hostPeopleComposeNoEventTitle,
            message: l10n.hostPeopleComposeNoEventBody,
            actions: [
              if (create != null)
                CatchButton(
                  key: const ValueKey<String>('host-compose-new-event'),
                  label: l10n.hostsHostEventsListLabelNewEvent,
                  onPressed: create,
                ),
            ],
          ),
        ),
        HostComposeStatus.ready => CatchData.ready(state),
      },
      sample: hostComposeSample,
      sectionsBuilder: (state) => [
        HostComposeTargetSection(
          state: state,
          audience: audience,
          onAudience: sending ? null : onAudience,
          onEvent: sending ? null : onEvent,
        ),
        HostComposeMessageField(
          message: message,
          event: state.event,
          onTemplate: onTemplate,
          sending: sending,
        ),
      ],
    );
  }
}

/// The event a message is about and who of its guests gets it, each with
/// Change while there is something else to choose.
class HostComposeTargetSection extends StatelessWidget {
  const HostComposeTargetSection({
    super.key,
    required this.state,
    required this.audience,
    required this.onAudience,
    required this.onEvent,
  });

  final HostComposeState state;
  final HostComposeAudience audience;

  /// Null while the message is on its way: then Change does nothing, and does
  /// not fade for that moment.
  final ValueChanged<HostComposeAudience>? onAudience;
  final ValueChanged<Event>? onEvent;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = state.event;
    final pickEvent = onEvent;
    final pickAudience = onAudience;
    final people = state.recipients(audience);
    return CatchSection(
      footer: people == 0
          ? CatchText(
              l10n.hostsHostBroadcastComposerSheetTextThisAudienceHasNo,
              key: const ValueKey<String>('host-compose-no-recipients'),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            )
          : null,
      children: [
        if (event != null)
          CatchMenu<Event>.anchored(
            items: [
              for (final option in state.events)
                CatchMenuItem(
                  value: option,
                  label: option.title,
                  sublabel: AppTimeFormatters.weekdayDayMonth(
                    option.localStartTime,
                  ),
                  selected: option.id == event.id,
                  variant: CatchMenuItemVariant.choice,
                ),
            ],
            onSelected: (option, _) => pickEvent?.call(option),
            builder: (context, controller, _) => CatchIndexRow(
              key: const ValueKey<String>('host-compose-event'),
              title: event.title,
              titleMaxLines: 2,
              subtitle: hostComposeEventLine(event),
              date: CatchIndexRowDate(
                day: AppTimeFormatters.shortWeekday(event.localStartTime),
                date: '${event.localStartTime.day}',
                format: catchFormatForActivity(event.activityKind),
              ),
              end: state.events.length < 2
                  ? const CatchRowEnd.none()
                  : CatchRowEnd.action(
                      key: const ValueKey<String>('host-compose-change-event'),
                      label: l10n.hostPeopleChange,
                      semanticLabel: l10n.hostPeopleComposeChangeEvent,
                      onPressed: () {
                        if (pickEvent != null) controller.open();
                      },
                    ),
              onTap: null,
            ),
          ),
        CatchMenu<HostComposeAudience>.anchored(
          items: [
            for (final option in HostComposeAudience.values)
              CatchMenuItem(
                value: option,
                label: hostComposeAudienceLabel(l10n, option),
                sublabel: l10n.hostPeopleComposePeople(
                  count: state.recipients(option),
                ),
                selected: option == audience,
                variant: CatchMenuItemVariant.choice,
              ),
          ],
          onSelected: (option, _) => pickAudience?.call(option),
          builder: (context, controller, _) => CatchIndexRow(
            key: const ValueKey<String>('host-compose-audience'),
            title: hostComposeAudienceLabel(l10n, audience),
            subtitle: l10n.hostPeopleComposePeople(count: people),
            icon: CatchIcons.people,
            end: CatchRowEnd.action(
              key: const ValueKey<String>('host-compose-change-audience'),
              label: l10n.hostPeopleChange,
              semanticLabel: l10n.hostPeopleComposeChangeAudience,
              onPressed: () {
                if (pickAudience != null) controller.open();
              },
            ),
            onTap: null,
          ),
        ),
      ],
    );
  }
}

/// The message, where guests see it, and a ready text to start from.
class HostComposeMessageField extends StatelessWidget {
  const HostComposeMessageField({
    super.key,
    required this.message,
    required this.event,
    required this.onTemplate,
    required this.sending,
  });

  final TextEditingController message;
  final Event? event;
  final ValueChanged<HostComposeTemplate>? onTemplate;
  final bool sending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = this.event;
    final pick = onTemplate;
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('host-compose-message'),
            copy: catchFieldCopy(l10n),
            title: l10n.hostPeopleComposeMessage,
            contract:
                CatchContractConstraints.sendEventBroadcastCallablePayloadBody,
            controller: message,
            placeholder: l10n.hostPeopleComposePlaceholder,
            helperText: l10n.hostInboxAnnouncementDisclosure,
            minLines: 5,
            maxLines: 12,
            inputMode: sending
                ? CatchTextInputMode.readOnly
                : CatchTextInputMode.editable,
            textCapitalization: TextCapitalization.sentences,
          ),
        ),
        if (pick != null && event != null)
          CatchSection(
            children: [
              CatchLinkRow(
                key: const ValueKey<String>('host-compose-ready-text'),
                title: l10n.hostPeopleComposeReadyText,
                onTap: () async {
                  if (sending) return;
                  final picked =
                      await showCatchSelectionSheet<HostComposeTemplate?>(
                        context: context,
                        title: l10n.hostPeopleComposeReadyText,
                        value: null,
                        items: [
                          for (final template in HostComposeTemplate.values)
                            CatchSelectionMenuItem(
                              value: template,
                              label: hostComposeTemplateLabel(l10n, template),
                              sublabel: hostComposeTemplateBody(
                                l10n,
                                template,
                                event,
                              ),
                            ),
                        ],
                      );
                  if (picked != null) pick(picked);
                },
              ),
            ],
          ),
      ],
    );
  }
}

/// The audience row's title.
String hostComposeAudienceLabel(
  AppLocalizations l10n,
  HostComposeAudience audience,
) => switch (audience) {
  HostComposeAudience.booked => l10n.hostPeopleComposeBooked,
  HostComposeAudience.waitlist => l10n.hostPeopleComposeWaitlist,
  HostComposeAudience.everyone => l10n.hostPeopleComposeEveryone,
};

/// A template's name.
String hostComposeTemplateLabel(
  AppLocalizations l10n,
  HostComposeTemplate template,
) => switch (template) {
  HostComposeTemplate.reminder =>
    l10n.hostsHostBroadcastComposerSheetLabelReminder,
  HostComposeTemplate.meetingPoint =>
    l10n.hostsHostBroadcastComposerSheetLabelMeetingPoint,
  HostComposeTemplate.change => l10n.hostsHostBroadcastComposerSheetLabelChange,
};

/// The message a template starts for an event.
String hostComposeTemplateBody(
  AppLocalizations l10n,
  HostComposeTemplate template,
  Event event,
) => switch (template) {
  HostComposeTemplate.reminder =>
    l10n.hostsHostBroadcastComposerSheetBodyforReminderForTitleDoors(
      title: event.title,
    ),
  HostComposeTemplate.meetingPoint =>
    l10n.hostsHostBroadcastComposerSheetBodyforWeAreMeetingAt(
      locationName: event.locationName,
    ),
  HostComposeTemplate.change =>
    l10n.hostsHostBroadcastComposerSheetBodyforQuickUpdateForTitle(
      title: event.title,
    ),
};

/// "7:30 PM · Harbour Room", on the event's own clock.
String hostComposeEventLine(Event event) {
  final time = AppTimeFormatters.time(event.localStartTime);
  return event.locationName.trim().isEmpty
      ? time
      : '$time · ${event.locationName}';
}
