import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/server_call.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show RequestOrganizerClaimCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_claims_repository.g.dart';

/// Claiming a page Catch already holds. `findClaimableOrganizers` lists the
/// pages it found for the signed-in person's verified number (the server
/// reads the number from the sign-in, never from the app);
/// `requestOrganizerClaim` asks for one, and staff or the website's
/// Instagram or Luma check approve it.
class OrganizerClaimsRepository {
  const OrganizerClaimsRepository(this._functions);

  static const _resource = 'organizerClaimRequests';

  final FirebaseFunctions _functions;

  /// The pages found for this person's number. While the feature is off the
  /// answer is [ClaimableOrganizers.none].
  Future<ClaimableOrganizers> findClaimableOrganizers() =>
      _functions.callServer(
        'findClaimableOrganizers',
        payload: const <String, Object?>{},
        action: 'find claimable organizers',
        resource: _resource,
        parse: ClaimableOrganizers.fromCallableData,
      );

  /// Asks to claim [organizerId]; returns the claim request's id.
  Future<String> requestClaim({
    required String organizerId,
    required String requesterName,
    required OrganizerClaimRole role,
  }) => _functions.callServer(
    'requestOrganizerClaim',
    payload: RequestOrganizerClaimCallableRequest(
      organizerId: organizerId,
      requesterName: requesterName.trim(),
      requesterRole: role.name,
    ).toJson(),
    action: 'request organizer claim',
    resource: _resource,
    parse: (data) {
      final requestId = data is Map<Object?, Object?>
          ? data['requestId']
          : null;
      if (requestId is! String || requestId.isEmpty) {
        throw StateError(
          'requestOrganizerClaim response was missing requestId.',
        );
      }
      return requestId;
    },
  );
}

// keepalive: account-free: one stateless callable client for claim reads
// and requests, shared by Catch Host setup across its steps.
@Riverpod(keepAlive: true)
OrganizerClaimsRepository organizerClaimsRepository(Ref ref) =>
    OrganizerClaimsRepository(ref.watch(firebaseFunctionsProvider));
