// The event chat pages Host mounts beside its messages: who is in the room,
// one person's event profile, and the host's own. Each capture draws the
// route's own screen.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_messaging/domain/event_chat_participant.dart';
import 'package:catch_messaging/domain/event_chat_profile.dart';
import 'package:catch_pages/chat/event_chat_controller.dart';
import 'package:catch_pages/chat/event_chat_participants_controller.dart';
import 'package:catch_pages/chat/event_chat_participants_screen.dart';
import 'package:catch_pages/chat/event_chat_screen.dart';
import 'package:catch_pages/chat/event_profile_controller.dart';
import 'package:catch_pages/chat/event_profile_screen.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shared/host_routed_shell_capture.dart';

const _uid = 'capture-host';
const _eventId = 'long-monsoon-trivia';
const _guestUid = 'lakshmi';

List<Object> _account() => [
  ...hostShellCaptureOverrides(_uid),
  uidProvider.overrideWithValue(const AsyncData<String?>(_uid)),
  watchUserProfileProvider.overrideWithValue(const AsyncData(null)),
];

// ---- Who is in the room ---------------------------------------------------

EventChatParticipantsState _room({required bool any}) =>
    EventChatParticipantsState(
      uid: _uid,
      access: const EventChatAccess(
        eventId: _eventId,
        title: 'The Long Monsoon Trivia Championship and Late Supper',
        organizerId: 'sea-face',
        roomStatus: 'open',
        roomRevision: 1,
        membershipStatus: 'joined',
        membershipRevision: 1,
        canManage: true,
        canJoin: true,
        canReadMessages: true,
        profileClaimRequired: false,
        termsVersion: 'event-chat-v1',
      ),
      page: EventChatParticipantPage(
        items: [
          if (any)
            for (final (index, name) in const [
              'Meher Shah',
              'Lakshmi Venkataraman Subramaniam',
              'Dev Patel',
              'Rhea Kapoor',
              'Sameer Shah',
              'Nikhil Rao',
              'Zoya Merchant',
              'Ishaan Bose',
              'Meera Iyer',
              'Kabir Rao',
              'Tara Bhattacharya',
              'Neel Verma',
            ].indexed)
              EventChatParticipant(
                uid: index == 0 ? _uid : 'guest-$index',
                displayName: name,
                isHost: index == 0,
              ),
        ],
        nextCursor: any
            ? const {'after': 'cursor', 'eventId': _eventId, 'accountUid': _uid}
            : null,
      ),
    );

class _Room extends EventChatParticipantsController {
  _Room(this._read);

  final Future<EventChatParticipantsState> Function() _read;

  @override
  Future<EventChatParticipantsState> build(String eventId) => _read();

  @override
  void setForeground(bool value) {}
}

List<Object> _participants(
  Future<EventChatParticipantsState> Function() read,
) => [
  ..._account(),
  eventChatParticipantsControllerProvider(
    _eventId,
  ).overrideWith(() => _Room(read)),
];

// ---- The room itself ------------------------------------------------------

/// The room with nothing said in it yet.
EventChatState _quietRoom() => EventChatState(
  uid: _uid,
  access: _room(any: false).access!,
  messages: const [],
  typing: const [],
  nextBeforeSequence: null,
  receivedAt: DateTime(2026, 10, 27, 16),
  serverTimeMillis: DateTime(2026, 10, 27, 16).millisecondsSinceEpoch,
);

/// The room on the day: the host's announcement, two guests and the host's
/// ordinary answer.
EventChatState _busyRoom() {
  final quiet = _quietRoom();
  EventChatMessage says(
    int sequence,
    String uid,
    String name,
    String text, {
    String kind = 'message',
  }) => EventChatMessage(
    messageId: 'message-$sequence',
    sequence: sequence,
    sentAt: DateTime(2026, 10, 27, 15, sequence),
    senderUid: uid,
    senderName: name,
    available: true,
    kind: kind,
    text: text,
    reply: null,
    reactionCounts: const {},
    myReaction: null,
    myReactionRevision: 0,
  );
  return EventChatState(
    uid: quiet.uid,
    access: quiet.access,
    messages: [
      says(
        1,
        _uid,
        'Meher Shah',
        'Doors open at eight. Tables fill up quickly, so come a little early.',
        kind: 'announcement',
      ),
      says(12, _guestUid, 'Lakshmi Venkataraman', 'Is there parking nearby?'),
      says(14, 'guest-1', 'Dev Patel', 'Behind the hall, last time I came.'),
      says(20, _uid, 'Meher Shah', 'Yes, behind the hall. See you tonight!'),
    ],
    typing: const [],
    nextBeforeSequence: null,
    receivedAt: quiet.receivedAt,
    serverTimeMillis: quiet.serverTimeMillis,
  );
}

/// The room as a host opens it, inside the app's own shell: a bar that covers
/// its composer shows here.
Widget _inShell() => const HostRoutedShellCapture(
  initialLocation: '/host/events',
  activeIndex: 1,
  child: EventChatScreen(eventId: _eventId),
);

class _Chat extends EventChatController {
  _Chat(this._read);

  final Future<EventChatState> Function() _read;

  @override
  Future<EventChatState> build(String eventId) => _read();

  @override
  void setForeground(bool value) {}
}

List<Object> _chat(Future<EventChatState> Function() read) => [
  ..._account(),
  eventChatControllerProvider(_eventId).overrideWith(() => _Chat(read)),
];

// ---- One person's event profile -------------------------------------------

EventParticipantProfile _guest({required bool shared}) =>
    EventParticipantProfile(
      eventId: _eventId,
      participantUid: _guestUid,
      displayName: 'Lakshmi Venkataraman Subramaniam',
      introduction: shared
          ? 'Eleven quizzes in, still looking for the tiebreak I can win. '
                'Happy to save a seat for anyone who comes alone.'
          : null,
      coreFields: [
        if (shared) ...[
          EventProfileField(id: 'age', value: 32),
          EventProfileField(id: 'occupation', value: 'Structural engineer'),
        ],
      ],
      cardFields: [
        if (shared) ...[
          EventProfileField(id: 'Best quiz round', value: 'Maps and rivers'),
          EventProfileField(
            id: 'Ask me about',
            value: 'Bridges, monsoon treks and how to carry four plates',
          ),
        ],
      ],
      photo: null,
    );

class _GuestProfile extends EventParticipantProfileController {
  _GuestProfile(this._read);

  final Future<EventParticipantProfile> Function() _read;

  @override
  Future<EventParticipantProfile> build(
    String eventId,
    String participantUid,
  ) => _read();

  @override
  void setForeground(bool value) {}
}

List<Object> _profile(Future<EventParticipantProfile> Function() read) => [
  ..._account(),
  eventParticipantProfileControllerProvider(
    _eventId,
    _guestUid,
  ).overrideWith(() => _GuestProfile(read)),
];

// ---- The host's own event profile -----------------------------------------

EventProfileEditorState _own({required bool any}) => EventProfileEditorState(
  uid: _uid,
  settings: EventProfileSettings(
    eventId: _eventId,
    organizerId: 'sea-face',
    revision: any ? 1 : 0,
    selection: !any
        ? null
        : EventProfileSelection(
            profileRevision: 2,
            membershipRevision: 1,
            coreFieldIds: const ['age', 'occupation'],
            photoId: null,
            card: null,
          ),
    canShare: true,
    profileRevision: 2,
    membershipRevision: 1,
    coreFields: any ? _guest(shared: true).coreFields : const [],
    photoIds: const [],
  ),
  cards: const [],
  nextCursor: null,
  card: !any
      ? null
      : FormProfileReview(
          responseId: 'response',
          organizerId: 'sea-face',
          formTitle: 'The Long Monsoon Trivia Championship: ask for a table',
          organizerName: 'Sea Face Social',
          profileRevision: 2,
          intakeRevision: 1,
          cardRevision: 1,
          claimedAt: DateTime.utc(2026, 9, 23),
          termsVersion: 'form-profile-claim-v1',
          fields: [
            for (final (id, label, value) in const [
              ('round', 'Best quiz round', 'Maps and rivers'),
              ('team', 'Your team name', 'The Very Late Suppers'),
              (
                'ask',
                'Ask me about',
                'Bridges, monsoon treks and how to carry four plates',
              ),
            ])
              FormProfileField(
                questionId: id,
                destination: FormProfileDestination.organizerCard,
                canonicalFieldId: null,
                label: label,
                kind: 'shortText',
                value: value,
              ),
          ],
          selectedCardQuestionIds: const ['round', 'ask'],
          currentProfile: null,
          currentLinkedinUrl: null,
        ),
);

class _OwnProfile extends EventProfileEditorController {
  _OwnProfile(this._read);

  final Future<EventProfileEditorState> Function() _read;

  @override
  Future<EventProfileEditorState> build(String eventId) => _read();

  @override
  void setForeground(bool value) {}
}

List<Object> _sharing(Future<EventProfileEditorState> Function() read) => [
  ..._account(),
  eventProfileEditorControllerProvider(
    _eventId,
  ).overrideWith(() => _OwnProfile(read)),
];

final hostChatPageCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_event_chat_participants',
    routeIds: const <String>['eventChatParticipantsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _participants(() async => _room(any: true)),
    builder: (context) => const EventChatParticipantsScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_participants_empty',
    routeIds: const <String>['eventChatParticipantsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _participants(() async => _room(any: false)),
    builder: (context) => const EventChatParticipantsScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_participants_loading',
    routeIds: const <String>['eventChatParticipantsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _participants(
      () => Completer<EventChatParticipantsState>().future,
    ),
    builder: (context) => const EventChatParticipantsScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_participants_error',
    routeIds: const <String>['eventChatParticipantsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _participants(
      () async => throw StateError('People could not load'),
    ),
    builder: (context) => const EventChatParticipantsScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_participant_profile',
    routeIds: const <String>['eventParticipantProfileScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _profile(() async => _guest(shared: true)),
    builder: (context) =>
        const EventProfileScreen(eventId: _eventId, participantUid: _guestUid),
  ),
  ScreenCaptureEntry(
    id: 'host_event_participant_profile_empty',
    routeIds: const <String>['eventParticipantProfileScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _profile(() async => _guest(shared: false)),
    builder: (context) =>
        const EventProfileScreen(eventId: _eventId, participantUid: _guestUid),
  ),
  ScreenCaptureEntry(
    id: 'host_event_participant_profile_loading',
    routeIds: const <String>['eventParticipantProfileScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _profile(
      () => Completer<EventParticipantProfile>().future,
    ),
    builder: (context) =>
        const EventProfileScreen(eventId: _eventId, participantUid: _guestUid),
  ),
  ScreenCaptureEntry(
    id: 'host_event_participant_profile_error',
    routeIds: const <String>['eventParticipantProfileScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _profile(
      () async => throw StateError('Profile could not load'),
    ),
    builder: (context) =>
        const EventProfileScreen(eventId: _eventId, participantUid: _guestUid),
  ),
  ScreenCaptureEntry(
    id: 'host_event_profile_sharing',
    routeIds: const <String>['eventProfileSharingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sharing(() async => _own(any: true)),
    builder: (context) => const EventProfileScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_profile_sharing_empty',
    routeIds: const <String>['eventProfileSharingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sharing(() async => _own(any: false)),
    builder: (context) => const EventProfileScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_profile_sharing_loading',
    routeIds: const <String>['eventProfileSharingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sharing(
      () => Completer<EventProfileEditorState>().future,
    ),
    builder: (context) => const EventProfileScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_profile_sharing_error',
    routeIds: const <String>['eventProfileSharingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sharing(
      () async => throw StateError('Profile could not load'),
    ),
    builder: (context) => const EventProfileScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat',
    routeIds: const <String>['eventChatScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _chat(() async => _busyRoom()),
    builder: (context) => _inShell(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_menu',
    routeIds: const <String>['eventChatScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _chat(() async => _busyRoom()),
    builder: (context) => _inShell(),
    drive: (tester) async {
      await tester.tap(find.byKey(const ValueKey('event-chat-menu')));
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_report',
    routeIds: const <String>['eventChatScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _chat(() async => _busyRoom()),
    builder: (context) => _inShell(),
    drive: (tester) async {
      final actions = find.byKey(
        const ValueKey('event-chat-message-actions-message-14'),
      );
      await Scrollable.ensureVisible(tester.element(actions), alignment: .5);
      await pumpFeatureUi(tester);
      await tester.tap(actions);
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Report message'));
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_hours',
    routeIds: const <String>['eventChatScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _chat(() async => _busyRoom()),
    builder: (context) => _inShell(),
    drive: (tester) async {
      await tester.tap(find.byKey(const ValueKey('event-chat-menu')));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Set opening hours'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Save hours'));
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_announcing',
    routeIds: const <String>['eventChatScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _chat(() async => _busyRoom()),
    builder: (context) => _inShell(),
    drive: (tester) async {
      await tester.tap(find.byKey(const ValueKey('event-chat-announce')));
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_empty',
    routeIds: const <String>['eventChatScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _chat(() async => _quietRoom()),
    builder: (context) => const EventChatScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_loading',
    routeIds: const <String>['eventChatScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _chat(() => Completer<EventChatState>().future),
    builder: (context) => const EventChatScreen(eventId: _eventId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_chat_error',
    routeIds: const <String>['eventChatScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _chat(
      () async => throw StateError('Chat could not load'),
    ),
    builder: (context) => const EventChatScreen(eventId: _eventId),
  ),
];
