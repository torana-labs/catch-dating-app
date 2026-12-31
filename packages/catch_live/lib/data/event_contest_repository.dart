import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/live_tags.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/permission_fallback.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show
        ManageEventContestsCallableRequest,
        ManageEventScreenLinkCallableRequest,
        ReportEventContestResultCallableRequest;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_contest_repository.g.dart';

/// What the host can do with matches and stage turns. The server says what
/// each one does in contracts/callables/manage_event_contests_payload.
enum EventContestAction {
  draw,
  show,
  call,
  finish,
  move,
  record,
  reopen,
  withdraw,
  restore,
  bringForward,
  reveal,
}

/// The big screen's private link: whether it is on, and what to do with it.
enum EventScreenLinkAction { view, turnOn, turnOff }

/// What a change to the matches meant for the event's times.
class EventContestsSaved {
  const EventContestsSaved({required this.minutesOver, this.leftOut = 0});

  factory EventContestsSaved.fromCallableData(Object? value) {
    if (value case {'minutesOver': final num minutesOver}) {
      return EventContestsSaved(
        minutesOver: minutesOver.toInt(),
        leftOut: (value['leftOut'] as num?)?.toInt() ?? 0,
      );
    }
    throw const FormatException('Invalid event matches response.');
  }

  /// How far past the event's end the last one is planned to run.
  final int minutesOver;

  /// After a draw: people who hold a place but are in no pair or team.
  final int leftOut;
}

/// An event's matches or stage turns. The server decides every change.
class EventContestRepository {
  const EventContestRepository(this._db, this._functions);

  static const _boards = 'eventContests';
  static const _marks = 'eventContestMarks';
  static const _entries = 'eventEntries';

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  /// The board; null until the host has made a draw.
  Stream<EventContestBoard?> watchBoard(String eventId) =>
      withBackendErrorStream(
        () => _db.collection(_boards).doc(eventId).snapshots().map((doc) {
          final data = doc.data();
          return data == null ? null : EventContestBoard.fromData(data);
        }),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'load event matches',
          resource: _boards,
        ),
      );

  /// The board as a guest sees it: null until the host shows it. A refused
  /// listener stops for good, and showing the board is what lets guests in,
  /// so this asks again until it is let in.
  Stream<EventContestBoard?> watchShownBoard(String eventId) async* {
    while (true) {
      try {
        await for (final board in watchBoard(eventId)) {
          yield board != null && board.shown ? board : null;
        }
        return;
      } on Object catch (error) {
        if (!isPermissionDenied(error)) rethrow;
        yield null;
      }
      await Future<void>.delayed(_askAgainAfter);
    }
  }

  static const _askAgainAfter = Duration(seconds: 20);

  /// Every judge's marks; only the event's hosts can read them all.
  Stream<List<EventContestMark>> watchMarks(String eventId) =>
      withBackendErrorStream(
        () => _db
            .collection(_marks)
            .where('eventId', isEqualTo: eventId)
            .limit(ReadLimitPolicy.boundedWorkingSet)
            .snapshots()
            .map(
              (snap) => [
                for (final doc in snap.docs)
                  EventContestMark.fromData(doc.data()),
              ],
            ),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'load judges marks',
          resource: _marks,
        ),
      );

  /// The bookings behind each entry in the draw, for the event's hosts.
  Stream<Map<String, List<String>>> watchEntryAttendees(String eventId) =>
      withBackendErrorStream(
        () => _db
            .collection(_entries)
            .where('eventId', isEqualTo: eventId)
            .limit(ReadLimitPolicy.boundedWorkingSet)
            .snapshots()
            .map(
              (snap) => {
                for (final doc in snap.docs)
                  doc.id:
                      (doc.data()['attendeeIds'] as List<Object?>? ?? const [])
                          .cast<String>(),
              },
            ),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'load who plays',
          resource: _entries,
        ),
      );

  /// The host's side. [contest] is the match or turn as the host sees it, so
  /// one that has changed since is refused.
  Future<EventContestsSaved> manage(
    String eventId,
    EventContestAction action, {
    EventContest? contest,
    String? entryId,
    List<String>? entryIds,
    String? resourceUnitId,
    DateTime? startsAt,
    bool? withoutAllMarks,
  }) => _manage(
    ManageEventContestsCallableRequest(
      eventId: eventId,
      action: action.name,
      contestId: contest?.id,
      sideEntryIds: contest?.sideEntryIds,
      entryId: entryId,
      entryIds: entryIds,
      resourceUnitId: resourceUnitId,
      startsAtMillis: startsAt?.millisecondsSinceEpoch,
      withoutAllMarks: withoutAllMarks,
    ),
  );

  /// The host's final score, or a correction.
  Future<void> record({
    required String eventId,
    required String contestId,
    required List<String> sideEntryIds,
    required List<int> scores,
  }) => _manage(
    ManageEventContestsCallableRequest(
      eventId: eventId,
      action: EventContestAction.record.name,
      contestId: contestId,
      sideEntryIds: sideEntryIds,
      scores: scores,
    ),
  );

  /// One side's score. The same score from both sides settles the match.
  Future<void> report({
    required String eventId,
    required String contestId,
    required List<String> sideEntryIds,
    required List<int> scores,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('reportEventContestResult')
        .call<Object?>(
          ReportEventContestResultCallableRequest(
            eventId: eventId,
            contestId: contestId,
            sideEntryIds: sideEntryIds,
            scores: scores,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'send match score',
      resource: _boards,
    ),
  );

  /// The secret at the end of the big screen's link; null while it is off.
  Future<String?> screenLink(String eventId, EventScreenLinkAction action) =>
      withBackendErrorContext(
        () async {
          final result = await _functions
              .httpsCallable('manageEventScreenLink')
              .call<Object?>(
                ManageEventScreenLinkCallableRequest(
                  eventId: eventId,
                  action: action.name,
                ).toJson(),
              );
          if (result.data case {'token': final String? token}) return token;
          throw const FormatException('Invalid big screen link.');
        },
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'change the big screen link',
          resource: 'eventScreenLinks',
        ),
      );

  Future<EventContestsSaved> _manage(
    ManageEventContestsCallableRequest request,
  ) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('manageEventContests')
          .call<Object?>(request.toJson());
      return EventContestsSaved.fromCallableData(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: '${request.action} event matches',
      resource: _boards,
    ),
  );
}

// keepalive: account-free: One Firebase-backed repository instance serves every
// event.
@Riverpod(keepAlive: true)
EventContestRepository eventContestRepository(Ref ref) =>
    EventContestRepository(
      ref.watch(firebaseFirestoreProvider),
      ref.watch(firebaseFunctionsProvider),
    );

@riverpod
Stream<EventContestBoard?> watchEventContestBoard(Ref ref, String eventId) =>
    ref.watch(eventContestRepositoryProvider).watchBoard(eventId);

@riverpod
Stream<EventContestBoard?> watchShownEventContestBoard(
  Ref ref,
  String eventId,
) => ref.watch(eventContestRepositoryProvider).watchShownBoard(eventId);

@riverpod
Stream<List<EventContestMark>> watchEventContestMarks(
  Ref ref,
  String eventId,
) => ref.watch(eventContestRepositoryProvider).watchMarks(eventId);

@riverpod
Stream<Map<String, List<String>>> watchEventEntryAttendees(
  Ref ref,
  String eventId,
) => ref.watch(eventContestRepositoryProvider).watchEntryAttendees(eventId);

/// The big screen's link as it stands, read when the host opens it.
@riverpod
Future<String?> eventScreenLink(Ref ref, String eventId) {
  ref.providesTags({LiveTags.screenLink(eventId)});
  return ref
      .watch(eventContestRepositoryProvider)
      .screenLink(eventId, EventScreenLinkAction.view);
}
