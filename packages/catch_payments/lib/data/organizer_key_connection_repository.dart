import 'package:catch_payments/data/payment_callable_requests.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_key_connection_repository.g.dart';

@riverpod
OrganizerKeyConnectionRepository organizerKeyConnectionRepository(Ref ref) =>
    OrganizerKeyConnectionRepository(
      functions: ref.watch(firebaseFunctionsProvider),
    );

/// Connects, lists, re-checks and disconnects an organizer's key-based
/// payment provider accounts through the provider's manager-only callable.
/// Every call returns the organizer's connections for that provider, newest
/// first. The secret key is sent once, with connect, and never returned.
class OrganizerKeyConnectionRepository {
  const OrganizerKeyConnectionRepository({required this._functions});

  final FirebaseFunctions _functions;

  Future<List<OrganizerKeyConnection>> list({
    required OrganizerKeyPaymentProvider provider,
    required String organizerId,
  }) => _call(provider, organizerId, OrganizerKeyConnectionAction.list);

  /// Checks [secretKey] with the provider and, if accepted, replaces any
  /// live connection of the same mode with a new one. Throws
  /// [OrganizerKeyRejectedException] when the provider refuses the key.
  Future<List<OrganizerKeyConnection>> connect({
    required OrganizerKeyPaymentProvider provider,
    required String organizerId,
    required String secretKey,
  }) async {
    try {
      return await _call(
        provider,
        organizerId,
        OrganizerKeyConnectionAction.connect,
        secretKey: secretKey,
      );
    } catch (error) {
      // The callable answers invalid-argument both when the key fails its
      // format check and when the provider refuses it.
      if (backendCallableErrorIdentity(error)?.code == 'invalid-argument') {
        throw OrganizerKeyRejectedException(provider);
      }
      rethrow;
    }
  }

  /// Asks the provider again whether the saved key still works.
  Future<List<OrganizerKeyConnection>> check({
    required OrganizerKeyPaymentProvider provider,
    required String organizerId,
    required String connectionId,
  }) => _call(
    provider,
    organizerId,
    OrganizerKeyConnectionAction.check,
    connectionId: connectionId,
  );

  Future<List<OrganizerKeyConnection>> disconnect({
    required OrganizerKeyPaymentProvider provider,
    required String organizerId,
    required String connectionId,
  }) => _call(
    provider,
    organizerId,
    OrganizerKeyConnectionAction.disconnect,
    connectionId: connectionId,
  );

  Future<List<OrganizerKeyConnection>> _call(
    OrganizerKeyPaymentProvider provider,
    String organizerId,
    OrganizerKeyConnectionAction action, {
    String? connectionId,
    String? secretKey,
  }) {
    final (name, payload) = switch (provider) {
      OrganizerKeyPaymentProvider.khalti => (
        'manageOrganizerKhaltiConnection',
        ManageOrganizerKhaltiConnectionCallableRequest(
          organizerId: organizerId,
          action: action.name,
          connectionId: connectionId,
          secretKey: secretKey,
        ).toJson(),
      ),
    };
    return withBackendErrorContext(
      () async {
        final result = await _functions
            .httpsCallable(name)
            .call<Object?>(payload);
        return organizerKeyConnectionsFromCallableData(result.data);
      },
      context: BackendErrorContext(
        service: BackendService.functions,
        action: 'manage ${provider.name} connection',
        resource: name,
      ),
      mapper: mapMissingCallableAsUnavailable,
    );
  }
}

/// Parses `{connections: [...]}` from a key-based connection callable,
/// rejecting any shape the response contract does not allow.
List<OrganizerKeyConnection> organizerKeyConnectionsFromCallableData(
  Object? data,
) {
  if (data case {'connections': final List<Object?> connections}) {
    return [
      for (final item in connections)
        switch (item) {
          {
            'connectionId': final String connectionId,
            'status': final String status,
            'mode': final String mode,
          }
              when connectionId.isNotEmpty =>
            OrganizerKeyConnection(
              connectionId: connectionId,
              status: _byName(OrganizerKeyConnectionStatus.values, status),
              mode: _byName(OrganizerKeyConnectionMode.values, mode),
              lastErrorCode: switch (item['lastErrorCode']) {
                final String code when code.isNotEmpty => code,
                _ => null,
              },
            ),
          _ => throw const FormatException('Invalid key connection.'),
        },
    ];
  }
  throw const FormatException('Invalid key connection response.');
}

T _byName<T extends Enum>(List<T> values, String name) =>
    values.where((value) => value.name == name).firstOrNull ??
    (throw FormatException('Unknown key connection value: $name'));
