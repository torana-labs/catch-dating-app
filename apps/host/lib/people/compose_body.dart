import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The typed field here whose length the server limits.
enum _ComposeField { message }

/// New message: the event and who of its guests gets it, then the message,
/// where guests see it, and a ready text to start from.
class HostComposeBody extends StatelessWidget {
  const HostComposeBody({
    super.key,
    required this.state,
    required this.audience,
    required this.message,
    required this.onMessage,
    required this.onAudience,
    required this.onEvent,
    required this.onRetry,
    this.onTemplate,
    this.onCreateEvent,
  });

  final HostComposeState state;
  final HostComposeAudience audience;

  /// The message being written.
  final String message;
  final ValueChanged<String> onMessage;
  final ValueChanged<HostComposeAudience> onAudience;
  final ValueChanged<Event> onEvent;
  final VoidCallback onRetry;

  /// Adds a ready text to the message.
  final ValueChanged<HostComposeTemplate>? onTemplate;

  /// Opens New event; null when the host may not create events.
  final VoidCallback? onCreateEvent;

  static final _limits = <Object, CatchFieldLimits>{
    _ComposeField.message:
        CatchContractConstraints.sendEventBroadcastCallablePayloadBody.limits,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final create = onCreateEvent;
    final pick = onTemplate;
    return CatchFormScope(
      limits: _limits,
      child: CatchDataBody<HostComposeState>(
        lane: CatchPageBodySize.reading,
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
          CatchSection(
            children: [
              if (state.event case final event?)
                CatchChoiceField<String>(
                  key: const ValueKey<String>('host-compose-event'),
                  label: l10n.hostPeopleComposeEvent,
                  value: event.id,
                  help:
                      '${AppTimeFormatters.weekdayDayMonth(event.localStartTime)}'
                      ' · ${hostComposeEventLine(event)}',
                  options: [
                    for (final option in {event, ...state.events})
                      CatchSelectionMenuItem(
                        value: option.id,
                        label: option.title,
                        sublabel: AppTimeFormatters.weekdayDayMonth(
                          option.localStartTime,
                        ),
                      ),
                  ],
                  onChanged: (id) => onEvent(
                    state.events.firstWhere((event) => event.id == id),
                  ),
                ),
              CatchChoiceField<HostComposeAudience>(
                key: const ValueKey<String>('host-compose-audience'),
                label: l10n.hostsHostAudienceRecipients,
                value: audience,
                help: state.recipients(audience) == 0
                    ? l10n.hostsHostBroadcastComposerSheetTextThisAudienceHasNo
                    : l10n.hostPeopleComposePeople(
                        count: state.recipients(audience),
                      ),
                options: [
                  for (final option in HostComposeAudience.values)
                    CatchSelectionMenuItem(
                      value: option,
                      label: hostComposeAudienceLabel(l10n, option),
                      sublabel: l10n.hostPeopleComposePeople(
                        count: state.recipients(option),
                      ),
                    ),
                ],
                onChanged: (option) => onAudience(option!),
              ),
              CatchTextField.paragraph(
                key: const ValueKey<String>('host-compose-message'),
                field: _ComposeField.message,
                label: l10n.hostPeopleComposeMessage,
                example: l10n.hostPeopleComposePlaceholder,
                help: l10n.hostInboxAnnouncementDisclosure,
                value: message,
                onChanged: onMessage,
                lines: 5,
              ),
            ],
          ),
          if ((pick, state.event) case (final pick?, final event?))
            CatchSection(
              children: [
                CatchLinkRow(
                  key: const ValueKey<String>('host-compose-ready-text'),
                  title: l10n.hostPeopleComposeReadyText,
                  onTap: () async {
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
      ),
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
