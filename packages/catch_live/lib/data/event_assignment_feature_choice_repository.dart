import 'package:catch_live/domain/event_assignment_feature_choice.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/server_call.dart';
import 'package:catch_platform/schema_contracts/generated/callables/list_event_assignment_feature_choices_callable_request.g.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assignment_feature_choice_repository.g.dart';

abstract interface class EventAssignmentFeatureChoiceStore {
  Future<EventAssignmentFeatureChoices> list(String eventId);
  Future<void> decide({
    required String eventId,
    required EventAssignmentFeatureChoice choice,
    required bool grant,
    required String requestId,
  });
}

@riverpod
EventAssignmentFeatureChoiceStore eventAssignmentFeatureChoiceStore(Ref ref) =>
    EventAssignmentFeatureChoiceRepository(
      ref.watch(firebaseFunctionsProvider),
    );

/// Matching consent is independent of form sharing and messaging permission.
class EventAssignmentFeatureChoiceRepository
    implements EventAssignmentFeatureChoiceStore {
  const EventAssignmentFeatureChoiceRepository(this._functions);
  final FirebaseFunctions _functions;

  @override
  Future<EventAssignmentFeatureChoices> list(String eventId) =>
      _functions.callServer(
        'listEventAssignmentFeatureChoices',
        payload: ListEventAssignmentFeatureChoicesCallableRequest(
          eventId: eventId,
        ).toJson(),
        action: 'review own event matching answers',
        resource: 'eventAssignmentFeatureConsents',
        parse: (data) => EventAssignmentFeatureChoices.fromJson(data, eventId),
        mapper: mapMissingCallableAsUnavailable,
      );

  @override
  Future<void> decide({
    required String eventId,
    required EventAssignmentFeatureChoice choice,
    required bool grant,
    required String requestId,
  }) => _functions.callServer(
    'setEventAssignmentFeatureConsent',
    payload: {
      'eventId': eventId,
      'featureId': choice.featureId,
      'responseId': choice.responseId,
      'decision': grant ? 'grant' : 'withdraw',
      'expectedRevision': choice.revision,
      'requestId': requestId,
    },
    action: 'save event matching permission',
    resource: 'eventAssignmentFeatureConsents',
    parse: (data) {
      final body = data;
      if (body is! Map ||
          body['eventId'] != eventId ||
          body['featureId'] != choice.featureId ||
          body['status'] != (grant ? 'granted' : 'withdrawn') ||
          body['revision'] is! int ||
          (body['revision'] as int) <= choice.revision ||
          body['receiptId'] is! String ||
          body['replayed'] is! bool) {
        throw const FormatException('Invalid matching decision response.');
      }
    },
    mapper: mapMissingCallableAsUnavailable,
  );
}
