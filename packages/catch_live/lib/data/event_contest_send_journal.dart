import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/persistence/command_journal_provider.dart';
import 'package:catch_platform/persistence/command_journal_storage.dart';
import 'package:catch_platform/persistence/local_command_journal.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_contest_send_journal.g.dart';

/// A match score that has not reached the server yet.
class EventContestSend {
  const EventContestSend({
    required this.id,
    required this.eventId,
    required this.contestId,
    required this.sideEntryIds,
    required this.scores,
    required this.asHost,
    required this.createdAt,
    this.status = LocalCommandStatus.pending,
    this.lastErrorCode,
  });

  factory EventContestSend.fromJson(Map<String, Object?> json) =>
      EventContestSend(
        id: json['clientOperationId']! as String,
        eventId: json['eventId']! as String,
        contestId: json['contestId']! as String,
        sideEntryIds: (json['sideEntryIds']! as List).cast<String>(),
        scores: (json['scores']! as List).cast<int>(),
        asHost: json['asHost']! as bool,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          json['createdAtMillis']! as int,
        ),
        status: LocalCommandStatus.values.byName(json['status']! as String),
        lastErrorCode: json['lastErrorCode'] as String?,
      );

  final String id;
  final String eventId;
  final String contestId;

  /// The sides whoever typed the score was looking at, in order.
  final List<String> sideEntryIds;
  final List<int> scores;

  /// The host's final score, rather than one side's word for it.
  final bool asHost;
  final DateTime createdAt;
  final LocalCommandStatus status;
  final String? lastErrorCode;

  /// The server refused it, so it has to be entered again.
  bool get refused => status == LocalCommandStatus.needsReview;

  Map<String, Object?> toJson() => {
    'clientOperationId': id,
    'eventId': eventId,
    'contestId': contestId,
    'sideEntryIds': sideEntryIds,
    'scores': scores,
    'asHost': asHost,
    'createdAtMillis': createdAt.millisecondsSinceEpoch,
    'status': status.name,
    'lastErrorCode': lastErrorCode,
  };
}

typedef EventContestSendJournal = LocalCommandJournal<EventContestSend>;

EventContestSendJournal createEventContestSendJournal({
  required Future<CommandJournalStorage> Function() storage,
  required String? Function() currentAccountId,
}) => LocalCommandJournal(
  storage: storage,
  namespace: 'event_contest_scores',
  currentAccountId: currentAccountId,
  codec: LocalCommandCodec(
    encode: (send) => send.toJson(),
    decode: EventContestSend.fromJson,
    scope: (send) => send.eventId,
    resources: (send) => {'contest:${send.contestId}'},
  ),
);

// keepalive: account-free: a durable command journal; it keys entries by the
// signed-in account inside.
@Riverpod(keepAlive: true)
EventContestSendJournal eventContestSendJournal(Ref ref) {
  final auth = ref.watch(firebaseAuthProvider);
  return createEventContestSendJournal(
    storage: ref.watch(commandJournalStorageProvider),
    currentAccountId: () => auth.currentUser?.uid,
  );
}
