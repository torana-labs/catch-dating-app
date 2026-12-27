import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show
        ConfirmOrganizerClaimVerificationCallableRequest,
        GetOrganizerClaimVerificationOptionsCallableRequest,
        StartOrganizerClaimVerificationCallableRequest;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_page_proof_repository.g.dart';

/// Whether a refused save needs the owner to prove the page they imported
/// first (functions/src/domain/organizers/mutateOrganizer.ts).
bool isOrganizerProofNeeded(Object error) =>
    _refusal(error) == 'import_verification_required';

/// Whether a proof call was refused because the page no longer needs one: it
/// was proven a moment ago, here or on another device.
bool isOrganizerProofDone(Object error) =>
    _refusal(error) == 'import_verification_not_needed';

Object? _refusal(Object error) =>
    backendCallableErrorDetails(error, code: 'failed-precondition')?['reason'];

/// Proving an imported Instagram or Luma page before it can be published.
/// The server makes the code, reads the proof and marks the page; this only
/// asks and watches. It shares its callables with claiming a page, so every
/// request names its purpose.
class OrganizerPageProofRepository {
  const OrganizerPageProofRepository(this._functions, this._firestore);

  static const attempts = 'organizerClaimVerifications';
  static const _purpose = 'importVerification';

  final FirebaseFunctions _functions;
  final FirebaseFirestore _firestore;

  Future<OrganizerProofOptions> fetchOptions(String organizerId) => _call(
    'getOrganizerClaimVerificationOptions',
    GetOrganizerClaimVerificationOptionsCallableRequest(
      organizerId: organizerId,
      purpose: _purpose,
    ).toJson(),
    OrganizerProofOptions.fromCallableData,
    action: 'read ways to prove the page',
  );

  /// The code to use; asking again while one is fresh returns the same code.
  Future<OrganizerProofAttempt> start({
    required String organizerId,
    required OrganizerProofMethod method,
  }) => _call(
    'startOrganizerClaimVerification',
    StartOrganizerClaimVerificationCallableRequest(
      organizerId: organizerId,
      method: method.name,
      purpose: _purpose,
    ).toJson(),
    OrganizerProofAttempt.fromCallableData,
    action: 'start proving the page',
  );

  /// Reads the Luma calendar for the code. An Instagram proof arrives by
  /// itself, through [watch].
  Future<OrganizerProofProgress> check(String attemptId) => _call(
    'confirmOrganizerClaimVerification',
    ConfirmOrganizerClaimVerificationCallableRequest(
      attemptId: attemptId,
    ).toJson(),
    (data) {
      final map = data is Map ? data : const <Object?, Object?>{};
      return OrganizerProofProgress.fromWire(
        map['status'],
        map['lastRejection'],
      );
    },
    action: 'check the page proof',
  );

  /// The caller's own attempt, as the server updates it.
  Stream<OrganizerProofProgress> watch(String attemptId) =>
      withBackendErrorStream(
        () => _firestore.collection(attempts).doc(attemptId).snapshots().map((
          snapshot,
        ) {
          final data = snapshot.data();
          final rejection = data?['lastRejection'];
          return OrganizerProofProgress.fromWire(
            data?['status'],
            rejection is Map ? rejection['reason'] : null,
          );
        }),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch the page proof',
          resource: attempts,
        ),
      );

  Future<T> _call<T>(
    String name,
    Map<String, Object?> payload,
    T Function(Object?) read, {
    required String action,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(name)
          .call<Object?>(payload);
      return read(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: attempts,
    ),
  );
}

// keepalive: account-free: one stateless client for the proof callables and
// the attempt listener; it holds no account data.
@Riverpod(keepAlive: true)
OrganizerPageProofRepository organizerPageProofRepository(Ref ref) =>
    OrganizerPageProofRepository(
      ref.watch(firebaseFunctionsProvider),
      ref.watch(firebaseFirestoreProvider),
    );
