import 'dart:async';

import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_events/domain/event_update_review.dart';
import 'package:catch_host_app/people/automations_controller.dart';
import 'package:catch_host_app/people/automations_screen.dart';
import 'package:catch_host_app/people/compose_controller.dart';
import 'package:catch_host_app/people/compose_screen.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/messages_controller.dart';
import 'package:catch_host_app/people/messages_filter_sheet.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_groups_controller.dart';
import 'package:catch_host_app/people/messages_screen.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_desktop_body.dart';
import 'package:catch_host_app/people/people_filter_sheet.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/person_screen.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/saved_group_body.dart';
import 'package:catch_host_app/people/saved_group_controller.dart';
import 'package:catch_host_app/people/saved_group_screen.dart';
import 'package:catch_host_app/people/sends/sends_controller.dart';
import 'package:catch_host_app/people/sends/sends_screen.dart';
import 'package:catch_host_app/people/widgets/compose_review_sheet.dart';
import 'package:catch_host_app/people/widgets/removed_people_sheet.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/misc.dart' show Override;

import 'people_fixtures.dart';

/// The People tab's capture fixtures: the boards' organizer on Tuesday 27
/// October, its directory, Rhea Kapoor, tonight's messages, a message to
/// Tuesday Trivia Night, the automatic messages, Trivia regulars and Sends.

/// The window the desktop list and detail board is drawn for.
const hostPeopleDesktopSize = Size(1440, 900);

/// Every People controller answered with the fixture data. Messages shows
/// [messages] (tonight's messages by default) for a list opened on
/// [messagesScope] and [messagesSegment], and [organizer] replaces the
/// signed-in organizer, for the loading and error captures. [state] is the
/// People list with no filter on, and [duplicates] its duplicates row, which
/// has nothing to review.
List<Override> hostPeopleCaptureOverrides({
  HostMessagesState? messages,
  HostInboxScope? messagesScope,
  HostInboxAudienceSegment messagesSegment = HostInboxAudienceSegment.booked,
  HostPeopleOrganizer? organizer,
  HostPeopleState? state,
  HostPeopleDuplicateSummary? duplicates,
}) {
  final organizerId = peopleOrganizer.id;
  return [
    hostPeopleOrganizerProvider(
      null,
    ).overrideWithValue(organizer ?? peopleOrganizerScope),
    hostPeopleOrganizerProvider(
      organizerId,
    ).overrideWithValue(organizer ?? peopleOrganizerScope),
    hostPeopleControllerProvider(
      HostPeopleRequest(organizerId: organizerId),
    ).overrideWithValue(state ?? peopleState()),
    hostPeopleDuplicateSummaryProvider(organizerId).overrideWithValue(
      duplicates ??
          const HostPeopleDuplicateSummary(
            openCount: 0,
            markedCount: 0,
            atLeast: false,
          ),
    ),
    hostPersonControllerProvider(
      organizerId,
      'rk',
    ).overrideWithValue(personState()),
    hostMessagesControllerProvider(
      HostMessagesRequest(
        organizerId: organizerId,
        day: DateTime(peopleNow.year, peopleNow.month, peopleNow.day),
        scope: messagesScope,
        segment: messagesSegment,
      ),
    ).overrideWithValue(messages ?? messagesState()),
    hostMessagesControllerProvider(
      HostMessagesRequest(
        organizerId: organizerId,
        day: DateTime(peopleNow.year, peopleNow.month, peopleNow.day),
        filter: HostMessagesFilter.unread,
      ),
    ).overrideWithValue(messagesState(filter: HostMessagesFilter.unread)),
    hostGroupThreadsProvider(
      organizerId,
    ).overrideWithValue(HostGroupThreads(threads: groupThreads)),
    hostSendsControllerProvider(
      HostSendsRequest(organizerId: organizerId, now: peopleNow),
    ).overrideWithValue(sendsState),
    hostComposeControllerProvider(
      HostComposeRequest(organizerId: organizerId, now: peopleNow),
    ).overrideWithValue(composeState),
    hostAutomationsControllerProvider(
      organizerId,
      DateTime(peopleNow.year, peopleNow.month),
    ).overrideWithValue(automationsState),
    hostEventMessagesProvider(
      organizerId,
    ).overrideWithValue(eventMessagesState),
    hostSavedGroupControllerProvider(
      organizerId,
      'trivia',
    ).overrideWithValue(savedGroupState),
  ];
}

Widget hostPeopleCapture() => const HostPeopleScreen();

/// The People filter sheet over nothing, with Regulars on.
Widget hostPeopleFilterCapture() =>
    hostPeopleFilterSheetWith(peopleState(filter: HostPeopleFilter.regulars));

/// The filter sheet with a tag and Reliable on as well.
Widget hostPeopleFilterCombinedCapture() =>
    hostPeopleFilterSheetWith(peopleFilteredState());

Widget hostPeopleFilterSheetWith(HostPeopleState state) =>
    HostPeopleFilterSheet(
      state: state,
      onFilter: (_) {},
      onMore: (_) {},
      onTag: (_) {},
      onReset: () {},
      onSaveAsGroup: () {},
      onOpenRemoved: () {},
      onOpenGroup: (_) {},
      onDone: () {},
    );

/// The phone list with a tag and Reliable on besides Regulars.
Widget hostPeopleFilteredCapture() => CatchScreen(
  body: HostPeopleBody(
    state: peopleFilteredState(),
    onSearch: (_) {},
    onFilters: () {},
    onOpenPerson: (_) {},
    onLoadMore: () {},
    onRetry: () {},
    onClearFilters: () {},
    onShareForm: () {},
    onCreateEvent: () {},
  ),
);

/// The same filters on an expanded window, before any match is found.
Widget hostPeopleFilteredWideCapture() => CatchScreen.fixed(
  body: HostPeopleDesktopBody(
    state: peopleFilteredState(people: const [], canLoadMore: true),
    person: null,
    selectedContactId: null,
    onSearch: (_) {},
    onFilters: () {},
    onSelectPerson: (_) {},
    onMessagePerson: () {},
    onAddTag: () {},
    onLoadMore: () {},
    onRetry: () {},
    onRetryPerson: () {},
    onRetryPersonHistory: () {},
    onClearFilters: () {},
    onShareForm: () {},
    onCreateEvent: () {},
    onRetryPersonCalls: () {},
  ),
);

/// A group saved from the People filters.
Widget hostFilterGroupCapture() => CatchScreen(
  body: HostSavedGroupBody(
    state: filterGroupState,
    atLeast: 0,
    onAtLeast: (_) {},
    onOpenPerson: (_) {},
    onRetry: () {},
    onAddPeople: () {},
    rulesFocus: FocusNode(),
  ),
);

Widget hostPeopleDesktopCapture() =>
    const HostPeopleScreen(initialContactId: 'rk');

Widget hostPersonCapture() =>
    HostPersonScreen(organizerId: peopleOrganizer.id, contactId: 'rk');

/// Messages, opened on [scope] and [segment] when given.
Widget hostMessagesCapture({
  HostInboxScope? scope,
  HostInboxAudienceSegment segment = HostInboxAudienceSegment.booked,
}) => HostMessagesScreen(
  now: peopleNow,
  initialScope: scope,
  initialSegment: segment,
);

/// Everything sent to one audience, opened on [groupThreads]' [index].
Widget hostGroupThreadCapture(int index) =>
    HostMessagesScreen(now: peopleNow, threadId: groupThreads[index].id);

/// The filter sheet over nothing, with Unread on.
Widget hostMessagesFilterCapture() => HostMessagesFilterSheet(
  state: HostMessagesState(
    status: HostMessagesStatus.ready,
    filter: HostMessagesFilter.unread,
    unreadCount: 3,
    scopes: HostMessagesScopes(events: [composeEvent]),
  ),
  onFilter: (_) {},
  onScope: (_) {},
  onDone: () {},
);

/// What to send, as New message opens it.
Widget hostSendChooserCapture() =>
    HostSendsScreen(startOnChooser: true, now: peopleNow);

/// Sends: the history and the handoffs still to send by hand.
Widget hostSendsCapture() => HostSendsScreen(now: peopleNow);

Widget hostComposeCapture() =>
    HostComposeScreen(organizerId: peopleOrganizer.id, now: peopleNow);

/// Where a compose capture's send stands.
enum HostComposeCaptureSend { pending, failed }

/// The compose screen with its send [send]: still in flight, or failed.
Widget hostComposeSendCapture(HostComposeCaptureSend send) =>
    _ComposeSendCapture(send: send);

class _ComposeSendCapture extends ConsumerStatefulWidget {
  const _ComposeSendCapture({required this.send});

  final HostComposeCaptureSend send;

  @override
  ConsumerState<_ComposeSendCapture> createState() =>
      _ComposeSendCaptureState();
}

class _ComposeSendCaptureState extends ConsumerState<_ComposeSendCapture> {
  final _pending = Completer<EventUpdateReview>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final send = HostComposeCommands.reviewMutation.run(
        ref,
        (_) => switch (widget.send) {
          HostComposeCaptureSend.pending => _pending.future,
          HostComposeCaptureSend.failed => Future.error(
            StateError('Capture announcement failed'),
          ),
        },
      );
      unawaited(send.then<void>((_) {}, onError: (Object _, StackTrace _) {}));
    });
  }

  @override
  Widget build(BuildContext context) => hostComposeCapture();
}

Widget hostAutomationsCapture() =>
    HostAutomationsScreen(organizerId: peopleOrganizer.id, now: peopleNow);

Widget hostSavedGroupCapture() =>
    HostSavedGroupScreen(organizerId: peopleOrganizer.id, audienceId: 'trivia');

/// Removed people, over nothing: one with a name, one without.
Widget hostRemovedPeopleCapture() => HostRemovedPeopleSheet(
  removed: HostRemovedPeople(
    truncated: false,
    people: [
      HostRemovedPerson(
        contactId: 'ib',
        displayName: 'Ishaan Bose',
        removedAt: DateTime(2026, 10, 21),
        revision: 3,
      ),
      HostRemovedPerson(
        contactId: 'nameless',
        displayName: null,
        removedAt: DateTime(2026, 10, 18),
        revision: 1,
      ),
    ],
  ),
  failed: false,
  restoring: false,
  onRestore: (_) {},
  onRetry: () {},
);

/// The last look before an update goes out; [refused] says why it can't.
Widget hostComposeReviewCapture({bool refused = false}) =>
    HostComposeReviewSheet(
      review: EventUpdateReview(
        status: refused ? EventUpdateStatus.refused : EventUpdateStatus.ready,
        previewHash: 'hash',
        headline: refused
            ? 'This update can’t be sent.'
            : 'Send an update to 74 guests of Tuesday Trivia Night.',
        lines: refused
            ? const ['You can send three updates an hour. Try again later.']
            : const [
                'Title: Tuesday Trivia Night',
                'Text: Doors open at 7:45, fifteen minutes later than planned.',
                '5 guests can’t get it in the app.',
              ],
        recipientCount: refused ? 0 : 74,
        partial: false,
      ),
    );

/// A person with two calls logged.
Widget hostPersonCallsCapture() => CatchScreen(
  body: HostPersonBody(
    state: HostPersonState(
      status: HostPersonStatus.ready,
      detail: peopleDetail(),
      calls: [
        for (final (day, outcome, note) in [
          (
            21,
            HostCustomerOutreachOutcome.reached,
            'Will bring two friends in November.',
          ),
          (12, HostCustomerOutreachOutcome.noAnswer, null),
        ])
          HostCustomerOutreach(
            outreachId: 'call-$day',
            channel: HostCustomerOutreachChannel.phoneCall,
            outcome: outcome,
            note: note,
            authorUid: 'manager-1',
            occurredAt: DateTime(2026, 10, day),
            createdAt: DateTime(2026, 10, day),
            updatedAt: DateTime(2026, 10, day),
            revision: 1,
          ),
      ],
    ),
    onMessage: () {},
    onAddTag: () {},
    onRetryHistory: () {},
    onRetry: () {},
    onRetryCalls: () {},
  ),
);

/// A person with older notes and WhatsApp stopped by the team.
Widget hostPersonNotesCapture() => CatchScreen(
  body: CatchPageBody(
    child: HostPersonBody(
      state: personState(
        detail: peopleDetail(notes: personNotes(3), whatsappPaused: true),
      ),
      onEditNote: (_) {},
      onMessage: () {},
      onAddTag: () {},
      onRetryHistory: () {},
      onRetry: () {},
      onRetryCalls: () {},
    ),
  ),
);
