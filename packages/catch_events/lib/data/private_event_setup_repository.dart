import 'package:catch_events/data/private_event_setup_models.dart';
import 'package:catch_events/data/read_models/host_event_summary_reads.dart';
import 'package:catch_events/domain/event_series_publication.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:cloud_functions/cloud_functions.dart';

export 'private_event_setup_models.dart';
export 'private_event_setup_view.dart';
export 'read_models/host_event_setup_view_reads.dart'
    show privateEventSetupViewProvider;
export 'read_models/host_event_summary_reads.dart' show HostEventDraftWindow;

// firestore-index: hostEventSummaries (organizerId:ASCENDING, status:ASCENDING, startTimeMillis:ASCENDING, __name__:ASCENDING)
class PrivateEventSetupRepository {
  const PrivateEventSetupRepository(this._functions, {this.summaries});

  /// The unpublished inventory read model; listing needs it.
  final HostEventSummaryReads? summaries;

  final FirebaseFunctions _functions;

  Future<PrivateEventCreateReceipt> create({
    required String organizerId,
    required String requestId,
    required PrivateEventBasics basics,
  }) {
    if (!basics.isValid) {
      throw ArgumentError.value(basics, 'basics', 'Invalid first-save fields');
    }
    return withBackendErrorContext(
      () async {
        final response = await _functions
            .httpsCallable('createPrivateEventSetup')
            .call<Object?>({
              'organizerId': organizerId,
              'requestId': requestId,
              'basics': basics.toJson(),
            });
        return PrivateEventCreateReceipt.fromResponse(response.data);
      },
      context: const BackendErrorContext(
        service: BackendService.functions,
        action: 'create private event',
        resource: 'createPrivateEventSetup',
      ),
    );
  }

  /// Creates a weekly series from one set of basics: [basics]' date is the
  /// first event, each later one a week after the one before. Each event has
  /// its own receipt under `$requestId-<index>`, so retrying the same
  /// [requestId] replays the events already made. [sourceEventId], the
  /// event the series repeats, is tagged as its first (index 0) and the new
  /// events count on from 1.
  Future<PrivateEventSeriesReceipt> createSeries({
    required String organizerId,
    required String requestId,
    required PrivateEventBasics basics,
    required int count,
    String? sourceEventId,
  }) {
    if (!basics.isValid || count < 2 || count > 8 || requestId.length > 124) {
      throw ArgumentError.value(basics, 'basics', 'Invalid series');
    }
    final date = DateTime.parse('${basics.localDate}T00:00:00Z');
    const weekdays = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];
    return withBackendErrorContext(
      () async {
        final response = await _functions
            .httpsCallable('createPrivateEventSeries')
            .call<Object?>({
              'organizerId': organizerId,
              'requestId': requestId,
              'sourceEventId': ?sourceEventId,
              'template': basics.toJson(),
              'cadence': {
                'kind': 'weekly',
                'weekday': weekdays[date.weekday - 1],
                'count': count,
              },
            });
        return PrivateEventSeriesReceipt.fromResponse(response.data);
      },
      context: const BackendErrorContext(
        service: BackendService.functions,
        action: 'create private event series',
        resource: 'createPrivateEventSeries',
      ),
    );
  }

  /// The most dates of a series one call publishes.
  static const seriesPublishLimit = 8;

  /// Publishes drafts of a weekly series. Each takes what it lacks from the
  /// series' published event; one that cannot be published never holds up
  /// the rest. Sending the same dates again publishes only what is left.
  Future<Map<String, EventSeriesDateOutcome>> publishSeries({
    required String organizerId,
    required String seriesId,
    required List<String> eventIds,
  }) => withBackendErrorContext(
    () async {
      final response = await _functions
          .httpsCallable('publishEventSeries')
          .call<Object?>({
            'organizerId': organizerId,
            'seriesId': seriesId,
            'eventIds': eventIds,
          });
      return eventSeriesDateOutcomes(response.data);
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'publish event series',
      resource: 'publishEventSeries',
    ),
  );

  Future<PrivateEventCreateReceipt> update(
    PrivateEventBasicsUpdateRequest request,
  ) {
    if (!request.isValid) {
      throw ArgumentError.value(request, 'request', 'Invalid basics update');
    }
    return withBackendErrorContext(
      () async {
        final response = await _functions
            .httpsCallable('updatePrivateEventBasics')
            .call<Object?>(request.toJson());
        final receipt = PrivateEventCreateReceipt.fromResponse(response.data);
        if (receipt.eventId != request.eventId) {
          throw const FormatException('Basics update changed event identity');
        }
        return receipt;
      },
      context: const BackendErrorContext(
        service: BackendService.functions,
        action: 'update private event basics',
        resource: 'updatePrivateEventBasics',
      ),
    );
  }

  /// Manager inventory for basics-only private events that cannot be decoded
  /// through the public rich Event model or a device-local draft list: the
  /// first [limit] active ones starting at or after [from], from the
  /// `hostEventSummaries` read model, while they are listened to. A missing
  /// directory marker is an error to retry, never a callable read.
  Stream<HostEventDraftWindow> watchDrafts({
    required String organizerId,
    required DateTime from,
    int limit = ReadLimitPolicy.privateEventSetupPage,
  }) {
    final reads = summaries;
    if (reads == null) {
      throw StateError('Private event inventory reads need the summaries.');
    }
    return withBackendErrorStream(
      () =>
          reads.watchDrafts(organizerId: organizerId, from: from, limit: limit),
      context: const BackendErrorContext(
        service: BackendService.firestore,
        action: 'watch private event setups',
        resource: 'hostEventSummaries',
      ),
    );
  }
}
