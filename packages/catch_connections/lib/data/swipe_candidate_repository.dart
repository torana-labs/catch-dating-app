import 'package:catch_connections/data/swipe_candidate_callable_response.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/server_call.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show EventIdCallableRequest;
import 'package:catch_profiles/profiles.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'swipe_candidate_repository.g.dart';

class SwipeCandidateRepository {
  const SwipeCandidateRepository(this._functions);

  final FirebaseFunctions _functions;

  Future<List<PublicProfile>> fetchCandidates({required String eventId}) =>
      _functions.callServer(
        'fetchSwipeCandidates',
        payload: EventIdCallableRequest(eventId: eventId).toJson(),
        action: 'fetch swipe candidates',
        parse: (data) => FetchSwipeCandidatesCallableResponse.fromCallableData(
          data,
        ).profiles,
      );
}

@riverpod
SwipeCandidateRepository swipeCandidateRepository(Ref ref) =>
    SwipeCandidateRepository(ref.watch(firebaseFunctionsProvider));

@riverpod
Future<List<PublicProfile>> swipeCandidates(Ref ref, String eventId) => ref
    .watch(swipeCandidateRepositoryProvider)
    .fetchCandidates(eventId: eventId);
