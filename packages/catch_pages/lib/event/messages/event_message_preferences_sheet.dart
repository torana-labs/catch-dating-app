import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_participant_context.dart';
import 'package:catch_live/domain/event_sender_preference.dart';
import 'package:catch_pages/event/messages/event_message_channel_accordion.dart';
import 'package:catch_pages/event/messages/event_message_preference_section.dart';
import 'package:catch_pages/event/messages/event_message_sender_section.dart';
import 'package:catch_pages/event/messages/event_participant_context_provider.dart';
import 'package:catch_pages/event/messages/event_sender_preference_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Resolves only the signed-in attendee. Opening this sheet cannot enroll a
/// phone or choose an attendee, and refresh never carries an old identity.
class EventMessagePreferencesSheet extends ConsumerStatefulWidget {
  const EventMessagePreferencesSheet({super.key, required this.eventId});
  final String eventId;
  @override
  ConsumerState<EventMessagePreferencesSheet> createState() =>
      _EventMessagePreferencesSheetState();
}

class _EventMessagePreferencesSheetState
    extends ConsumerState<EventMessagePreferencesSheet>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final query = eventParticipantContextReaderProvider(widget.eventId);
    final review = ref.read(query).asData?.value;
    final identity = review?.isCurrent == true ? review!.view.identity : null;
    if (identity case EventParticipantLinked(:final scope)) {
      for (final channel in EventSenderChannel.values) {
        final sender = eventSenderPreferenceControllerProvider(
          EventSenderPreferenceScope(
            channel: channel,
            eventId: scope.eventId,
            attendeeId: scope.attendeeId,
          ),
        );
        if (ref.read(sender.exists)) {
          unawaited(ref.read(sender.notifier).refresh());
        }
      }
    }
    // Loading hides the old identity. Channel owners preserve uncertain writes
    // and refresh only when they do not have a request awaiting confirmation.
    ref.read(query.notifier).reload();
  }

  @override
  Widget build(BuildContext context) {
    final query = eventParticipantContextReaderProvider(widget.eventId);
    final page = ref.watch(query);
    final l = context.l10n;
    void reload() => ref.read(query.notifier).reload();
    return CatchSheet.sections([
      CatchAsyncBoundary<EventParticipantContextReview>.body(
        value: page,
        retainDataOn: const {},
        failed: l.eventMatchingFailed,
        onRetry: reload,
        builder: (data) {
          if (data case CatchDataFailed(:final state)) return state;
          // An answer that is no longer current stays hidden until the new one.
          final identity = switch (data) {
            CatchDataReady(:final value) when value.isCurrent =>
              value.view.identity,
            _ => null,
          };
          final scope = switch (identity) {
            EventParticipantLinked(:final scope) => scope,
            _ => null,
          };
          return CatchStack(
            children: [
              CatchText(
                switch (identity) {
                  EventParticipantUnlinked() => l.eventMessagesUnlinked,
                  EventParticipantAmbiguous() => l.eventMessagesAmbiguous,
                  EventParticipantLinked() || null => l.eventMessagesIntro,
                },
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              if (identity != null && scope == null)
                CatchButton(
                  label: l.eventMessagesRefresh,
                  variant: CatchButtonVariant.secondary,
                  onPressed: reload,
                )
              else
                CatchSection(
                  children: [
                    if (scope == null)
                      for (final channel in EventMessageChannel.values)
                        CatchSkeleton.content(
                          child: EventMessageChannelAccordion(
                            channel: channel,
                            summary: l.eventMessagesNotSet,
                            child: const SizedBox.shrink(),
                          ),
                        ),
                    if (scope != null)
                      for (final channel in EventSenderChannel.values)
                        EventMessageSenderSection(
                          key: ValueKey('messages.${channel.name}'),
                          scope: EventSenderPreferenceScope(
                            channel: channel,
                            eventId: scope.eventId,
                            attendeeId: scope.attendeeId,
                          ),
                        ),
                  ],
                ),
            ],
          );
        },
      ),
    ], title: l.eventMessagesTitle);
  }
}
