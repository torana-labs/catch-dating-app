import 'package:catch_profiles/profiles.dart';

/// Typed response for the `fetchEventSuccessWingmanCandidates` callable.
///
/// Validated by `test/architecture/callable_dto_contracts_test.dart` against
/// `contracts/callable_responses/fetch_event_success_wingman_candidates_response.schema.json`.
final class FetchEventSuccessWingmanCandidatesCallableResponse {
  const FetchEventSuccessWingmanCandidatesCallableResponse({
    required this.profiles,
  });

  factory FetchEventSuccessWingmanCandidatesCallableResponse.fromCallableData(
    Object? data,
  ) => FetchEventSuccessWingmanCandidatesCallableResponse(
    profiles: publicProfilesFromCallableResponse(
      data,
      callableName: 'fetchEventSuccessWingmanCandidates',
    ),
  );

  final List<PublicProfile> profiles;
}
