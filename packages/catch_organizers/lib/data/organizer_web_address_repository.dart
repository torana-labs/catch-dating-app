import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_web_address_repository.g.dart';

/// An organizer's own web address. Every answer is the whole standing, so
/// nothing is read again after a change.
class OrganizerWebAddressRepository {
  const OrganizerWebAddressRepository(this._functions);

  final FirebaseFunctions _functions;

  Future<WebAddressStanding> read(String organizerId) => _call(
    'getOrganizerDomain',
    organizerId,
    GetOrganizerDomainCallableRequest(organizerId: organizerId).toJson(),
  );

  /// Asks for [hostname] as the owner typed it.
  Future<WebAddressStanding> request(String organizerId, String hostname) =>
      _call(
        'requestOrganizerDomain',
        organizerId,
        RequestOrganizerDomainCallableRequest(
          organizerId: organizerId,
          hostname: hostname,
        ).toJson(),
      );

  /// Looks for the records now, and moves the address on when they are there.
  Future<WebAddressStanding> check(
    String organizerId,
    OrganizerWebAddress address,
  ) => _call(
    'checkOrganizerDomain',
    organizerId,
    CheckOrganizerDomainCallableRequest(
      organizerId: organizerId,
      hostname: address.hostname,
      generation: address.generation,
    ).toJson(),
  );

  Future<WebAddressStanding> remove(
    String organizerId,
    OrganizerWebAddress address,
  ) => _call(
    'removeOrganizerDomain',
    organizerId,
    RemoveOrganizerDomainCallableRequest(
      organizerId: organizerId,
      hostname: address.hostname,
      generation: address.generation,
    ).toJson(),
  );

  Future<WebAddressStanding> _call(
    String name,
    String organizerId,
    Map<String, Object?> payload,
  ) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(name)
          .call<Object?>(payload);
      return WebAddressStanding.fromResponse(
        result.data,
        organizerId: organizerId,
      );
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: name,
      resource: organizerId,
    ),
    mapper: mapMissingCallableAsUnavailable,
  );
}

@riverpod
OrganizerWebAddressRepository organizerWebAddressRepository(Ref ref) =>
    OrganizerWebAddressRepository(ref.watch(firebaseFunctionsProvider));

/// One organizer's web address for as long as a screen shows it.
@riverpod
class OrganizerWebAddressStanding extends _$OrganizerWebAddressStanding {
  @override
  Future<WebAddressStanding> build(String organizerId) =>
      ref.watch(organizerWebAddressRepositoryProvider).read(organizerId);

  Future<void> request(String hostname) =>
      _change((repository) => repository.request(organizerId, hostname.trim()));

  Future<void> check(OrganizerWebAddress address) =>
      _change((repository) => repository.check(organizerId, address));

  Future<void> remove(OrganizerWebAddress address) =>
      _change((repository) => repository.remove(organizerId, address));

  /// Shows what the server answered. A refusal keeps what is shown.
  Future<void> _change(
    Future<WebAddressStanding> Function(OrganizerWebAddressRepository) send,
  ) async {
    final next = await send(ref.read(organizerWebAddressRepositoryProvider));
    if (ref.mounted) state = AsyncData(next);
  }
}
