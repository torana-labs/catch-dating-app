// Review captures for the two sheets an event opens over what a guest allows:
// messages about the event, and answers used to group people. Synthetic text
// only.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_live/data/event_assignment_feature_choice_repository.dart';
import 'package:catch_live/data/event_participant_context_repository.dart';
import 'package:catch_live/data/event_sender_preference_repository.dart';
import 'package:catch_live/domain/event_assignment_feature_choice.dart';
import 'package:catch_live/domain/event_participant_context.dart';
import 'package:catch_live/domain/event_sender_preference.dart';
import 'package:catch_pages/event/messages/event_assignment_feature_sheet.dart';
import 'package:catch_pages/event/messages/event_message_preferences_sheet.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _eventId = 'event-1';

final eventConsentSheetsCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'event_messages_sheet',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _messages(_linked),
    builder: (context) => const _SheetFrame(_messagesSheet),
  ),
  ScreenCaptureEntry(
    id: 'event_messages_sheet_loading',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _messages(
      () => Completer<EventParticipantContext>().future,
    ),
    builder: (context) => const _SheetFrame(_messagesSheet),
  ),
  ScreenCaptureEntry(
    id: 'event_messages_sheet_error',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _messages(
      () async => throw StateError('guest list failed'),
    ),
    builder: (context) => const _SheetFrame(_messagesSheet),
  ),
  ScreenCaptureEntry(
    id: 'event_answers_sheet',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _answers(() async => _choices),
    builder: (context) => const _SheetFrame(_answersSheet),
  ),
  ScreenCaptureEntry(
    id: 'event_answers_sheet_loading',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _answers(
      () => Completer<EventAssignmentFeatureChoices>().future,
    ),
    builder: (context) => const _SheetFrame(_answersSheet),
  ),
  ScreenCaptureEntry(
    id: 'event_answers_sheet_error',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _answers(() async => throw StateError('choices failed')),
    builder: (context) => const _SheetFrame(_answersSheet),
  ),
  ScreenCaptureEntry(
    id: 'event_answers_sheet_empty',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _answers(
      () async => const EventAssignmentFeatureChoices(_eventId, []),
    ),
    builder: (context) => const _SheetFrame(_answersSheet),
  ),
  ScreenCaptureEntry(
    id: 'event_answers_sheet_save_pending',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _answers(
      () async => _choices,
      decide: () => Completer<void>().future,
    ),
    builder: (context) => const _SheetFrame(_answersSheet),
    drive: _allow,
  ),
  ScreenCaptureEntry(
    id: 'event_answers_sheet_save_error',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _answers(
      () async => _choices,
      decide: () async => throw StateError('choice refused'),
    ),
    builder: (context) => const _SheetFrame(_answersSheet),
    drive: _allow,
  ),
];

const _messagesSheet = EventMessagePreferencesSheet(eventId: _eventId);
const _answersSheet = EventAssignmentFeatureSheet(eventId: _eventId);

Future<void> _allow(WidgetTester tester) async {
  await tester.tap(find.text('Allow for this event'));
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
}

const _choices = EventAssignmentFeatureChoices(_eventId, [
  EventAssignmentFeatureChoice(
    featureId: 'pace',
    responseId: 'response-1',
    questionLabel: 'Which pace feels comfortable?',
    answerLabel: 'Easy conversational pace',
    status: EventAssignmentFeatureChoiceStatus.notGranted,
    revision: 0,
    canGrant: true,
  ),
  EventAssignmentFeatureChoice(
    featureId: 'evening',
    responseId: 'response-1',
    questionLabel: 'What would make a good evening?',
    answerLabel: 'Meeting a few new people',
    status: EventAssignmentFeatureChoiceStatus.granted,
    revision: 1,
    canGrant: true,
  ),
]);

final _signedIn = uidProvider.overrideWithValue(
  const AsyncData<String?>('guest-1'),
);

List<Object> _messages(Future<EventParticipantContext> Function() context) => [
  _signedIn,
  eventParticipantContextRepositoryProvider.overrideWith(
    (ref) => _Participants(context),
  ),
  eventSenderPreferenceRepositoryProvider.overrideWith((ref) => _Senders()),
];

List<Object> _answers(
  Future<EventAssignmentFeatureChoices> Function() list, {
  Future<void> Function()? decide,
}) => [
  _signedIn,
  eventAssignmentFeatureChoiceStoreProvider.overrideWithValue(
    _Choices(list, decide),
  ),
];

Future<EventParticipantContext> _linked() async =>
    EventParticipantContext.fromStatusRow(
      const {
        'eventId': _eventId,
        'uid': 'guest-1',
        'organizerId': 'organizer-1',
        'rosterLink': {'kind': 'linked', 'attendeeId': 'attendee-1'},
      },
      eventId: _eventId,
      subjectUid: 'guest-1',
      serverTime: 1000,
    );

class _SheetFrame extends StatelessWidget {
  const _SheetFrame(this.sheet);

  final Widget sheet;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: sheet),
  );
}

class _Participants extends Fake implements EventParticipantContextRepository {
  _Participants(this._context);

  final Future<EventParticipantContext> Function() _context;

  @override
  Future<EventParticipantContext> fetch({
    required String eventId,
    required String subjectUid,
  }) => _context();
}

/// No sender has anything to choose yet.
class _Senders extends Fake implements EventSenderPreferenceRepository {
  @override
  Future<EventSenderPreferencePage> list(
    EventSenderPreferenceScope scope, {
    String? cursor,
  }) async => EventSenderPreferencePage.fromCallableData(
    {
      'eventId': scope.eventId,
      'attendeeId': scope.attendeeId,
      'serverTime': 1000,
      'configuredSenderId': null,
      'previousSenderIds': const <String>[],
      'nextCursor': null,
    },
    expectedScope: scope,
    after: cursor,
  );
}

class _Choices extends Fake implements EventAssignmentFeatureChoiceStore {
  _Choices(this._list, this._decide);

  final Future<EventAssignmentFeatureChoices> Function() _list;
  final Future<void> Function()? _decide;

  @override
  Future<EventAssignmentFeatureChoices> list(String eventId) => _list();

  @override
  Future<void> decide({
    required String eventId,
    required EventAssignmentFeatureChoice choice,
    required bool grant,
    required String requestId,
  }) => _decide!();
}
