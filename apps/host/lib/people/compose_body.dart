import 'package:catch_events/domain/event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The compose screen in board order: who it is from, New message, the
/// audience row with Change, the message, and the event it goes to.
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
    required this.onNewEvent,
    this.onTemplate,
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

  /// Makes an event, when there is none to write about.
  final VoidCallback onNewEvent;

  /// Fills the message from a template.
  final ValueChanged<HostComposeTemplate>? onTemplate;
  final bool sending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final heading = CatchStack(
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
    );
    final event = state.event;
    final reach = state.recipients(audience);
    final Widget? instead = switch (state.status) {
      HostComposeStatus.loading || HostComposeStatus.ready => null,
      HostComposeStatus.error => CatchLocalizedErrorState(
        state.error ?? StateError('The events could not be read'),
        title: l10n.hostPeopleComposeErrorTitle,
        context: AppErrorContext.event,
        onRetry: onRetry,
      ),
      // The event asked for is gone, and others are still to come.
      HostComposeStatus.noEvent when state.events.isNotEmpty =>
        CatchEmptyState.because(
          CatchEmptyReason.gone(
            title: l10n.emptyEventGoneTitle,
            back: CatchEmptyAction(
              label: l10n.hostsHostAudienceChooseEvent,
              onPressed: () => onEvent(state.events.first),
            ),
          ),
          icon: CatchIcons.event,
        ),
      HostComposeStatus.noEvent => CatchEmptyState.because(
        CatchEmptyReason.needsFirst(
          title: l10n.emptyNewMessageNoEventsTitle,
          message: l10n.emptyNewMessageNoEventsBody,
          action: CatchEmptyAction(
            key: const ValueKey<String>('host-compose-new-event'),
            label: l10n.hostEventsNew,
            onPressed: onNewEvent,
          ),
        ),
        icon: CatchIcons.event,
      ),
    };
    final content = switch (state.status) {
      HostComposeStatus.loading => const CatchSkeleton.page(
        CatchSkeletonBlock.form,
      ),
      HostComposeStatus.error || HostComposeStatus.noEvent => null,
      HostComposeStatus.ready => CatchStack(
        gap: CatchStackGap.g16,
        children: [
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
            onSelected: (option, _) => onAudience(option),
            builder: (context, controller, _) => CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchIndexRow(
                  key: const ValueKey<String>('host-compose-audience'),
                  title: hostComposeAudienceLabel(l10n, audience),
                  subtitle: l10n.hostPeopleComposePeople(count: reach),
                  icon: CatchIcons.people,
                  // With nobody to reach, the row below opens the same list.
                  end: reach == 0
                      ? const CatchRowEnd.none()
                      : CatchRowEnd.action(
                          label: l10n.hostPeopleChange,
                          onPressed: sending ? null : controller.open,
                        ),
                  onTap: null,
                ),
                if (reach == 0)
                  CatchSection(
                    key: const ValueKey<String>('host-compose-no-recipients'),
                    whenEmpty: CatchEmptyReason.gone(
                      title: l10n.emptyNewMessageNobodyToSendToTitle,
                      back: CatchEmptyAction(
                        key: const ValueKey<String>('host-compose-regroup'),
                        label: l10n.emptyNewMessageNobodyToSendToAction,
                        onPressed: controller.open,
                      ),
                    ),
                    children: const [],
                  ),
              ],
            ),
          ),
          CatchNotice.inline(
            key: const ValueKey<String>('host-compose-disclosure'),
            title: l10n.hostSendsCatchAnnouncementChannel,
            body: l10n.hostInboxAnnouncementDisclosure,
          ),
          if (onTemplate case final pick? when event != null)
            CatchSection(
              title: l10n.hostsHostBroadcastComposerSheetTextTemplate,
              children: [
                for (final template in HostComposeTemplate.values)
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-compose-template-${template.name}',
                    ),
                    title: hostComposeTemplateLabel(l10n, template),
                    subtitle: hostComposeTemplateDescription(l10n, template),
                    onTap: sending ? null : () => pick(template),
                    end: const CatchRowEnd.opens(),
                  ),
              ],
            ),
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('host-compose-message'),
              copy: catchFieldCopy(l10n),
              title: l10n.hostPeopleComposeMessage,
              contract: CatchContractConstraints
                  .sendEventBroadcastCallablePayloadBody,
              controller: message,
              placeholder: l10n.hostPeopleComposePlaceholder,
              minLines: 5,
              maxLines: 5,
              states: {if (sending) WidgetState.disabled},
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          if (event != null)
            CatchStack(
              gap: CatchStackGap.g4,
              children: [
                CatchText(
                  l10n.hostPeopleComposeEvent,
                  variant: CatchTextVariant.labelAction,
                ),
                CatchMenu<Event>.anchored(
                  items: [
                    for (final option in state.events)
                      CatchMenuItem(
                        value: option,
                        label: option.title,
                        sublabel: AppTimeFormatters.weekdayDayMonth(
                          option.startTime,
                        ),
                        selected: option.id == event.id,
                        variant: CatchMenuItemVariant.choice,
                      ),
                  ],
                  onSelected: (option, _) => onEvent(option),
                  builder: (context, controller, _) => CatchIndexRow(
                    key: const ValueKey<String>('host-compose-event'),
                    title: event.title,
                    subtitle: hostComposeEventLine(context, event),
                    date: CatchIndexRowDate(
                      day: AppTimeFormatters.shortWeekday(event.startTime),
                      date: '${event.startTime.day}',
                      format: catchFormatForActivity(event.activityKind),
                    ),
                    end: state.events.length > 1
                        ? CatchRowEnd.action(
                            label: l10n.hostPeopleChange,
                            onPressed: sending ? null : controller.open,
                          )
                        : const CatchRowEnd.none(),
                    onTap: null,
                  ),
                ),
              ],
            ),
        ],
      ),
    };
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      body: instead,
      children: [heading, ?content],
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

/// What a template is for.
String hostComposeTemplateDescription(
  AppLocalizations l10n,
  HostComposeTemplate template,
) => switch (template) {
  HostComposeTemplate.reminder =>
    l10n.hostsHostBroadcastComposerSheetDescriptionConfirmTimingAndHelp,
  HostComposeTemplate.meetingPoint =>
    l10n.hostsHostBroadcastComposerSheetDescriptionShareArrivalNotesParking,
  HostComposeTemplate.change =>
    l10n.hostsHostBroadcastComposerSheetDescriptionCallOutAnImportant,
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

/// "7:30 PM · Harbour Room".
String hostComposeEventLine(BuildContext context, Event event) {
  final time = DateFormat.jm(
    Localizations.localeOf(context).toLanguageTag(),
  ).format(event.startTime);
  return event.locationName.trim().isEmpty
      ? time
      : '$time · ${event.locationName}';
}
