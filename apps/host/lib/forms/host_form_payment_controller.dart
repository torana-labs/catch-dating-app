import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_form_payment_controller.g.dart';

class HostFormPaymentSetupState {
  const HostFormPaymentSetupState({
    required this.setup,
    this.pending = false,
    this.error,
    this.membershipsNotEnded = 0,
  });
  final HostFormPaymentSetup setup;
  final bool pending;
  final Object? error;

  /// How many memberships the last disconnect could not end. Kept until a
  /// later one ends them or the account is no longer connected.
  final int membershipsNotEnded;
}

@riverpod
class HostFormPaymentController extends _$HostFormPaymentController {
  @override
  Future<HostFormPaymentSetupState> build(String organizerId) async =>
      HostFormPaymentSetupState(
        setup: await ref
            .read(hostFormsRepositoryProvider)
            .managePaymentConnection(
              organizerId: organizerId,
              action: HostFormPaymentConnectionAction.list,
            ),
      );

  Future<void> refresh([String? selectedConnectionId]) {
    final setup = state.asData?.value.setup;
    final ready = setup?.connections.where((connection) => connection.ready);
    final selected =
        ready
            ?.where(
              (connection) => connection.connectionId == selectedConnectionId,
            )
            .firstOrNull ??
        ready?.firstOrNull;
    return setup?.available == true && selected != null
        ? _run(
            HostFormPaymentConnectionAction.refresh,
            connectionId: selected.connectionId,
          )
        : _run(HostFormPaymentConnectionAction.list);
  }

  Future<void> connect() => _run(HostFormPaymentConnectionAction.begin);

  /// Replaces connections that can no longer take payments with a fresh one.
  /// The stale ones are disconnected first, so the organizer keeps a single
  /// Razorpay account for events, forms and memberships.
  Future<void> reconnect() => _run(
    HostFormPaymentConnectionAction.begin,
    replacing: state.asData?.value.setup.staleConnectionIds ?? const [],
  );

  /// [endMemberships] first ends the memberships that renew on the account,
  /// which stays connected when some could not be ended.
  Future<void> disconnect(String connectionId, {bool endMemberships = false}) =>
      _run(
        HostFormPaymentConnectionAction.disconnect,
        connectionId: connectionId,
        endMemberships: endMemberships,
      );

  Future<void> _run(
    HostFormPaymentConnectionAction action, {
    String? connectionId,
    List<String> replacing = const [],
    bool endMemberships = false,
  }) async {
    final current = state.asData?.value;
    if (current == null ||
        current.pending ||
        (action != HostFormPaymentConnectionAction.list &&
            !current.setup.available)) {
      return;
    }
    final repository = ref.read(hostFormsRepositoryProvider);
    final links = ref.read(externalLinkControllerProvider);
    state = AsyncData(
      HostFormPaymentSetupState(
        setup: current.setup,
        pending: true,
        membershipsNotEnded: current.membershipsNotEnded,
      ),
    );
    try {
      for (final staleId in replacing) {
        await repository.managePaymentConnection(
          organizerId: organizerId,
          action: HostFormPaymentConnectionAction.disconnect,
          connectionId: staleId,
        );
        if (!ref.mounted) return;
      }
      final result = await repository.managePaymentConnection(
        organizerId: organizerId,
        action: action,
        connectionId: connectionId,
        endMemberships: endMemberships,
      );
      if (!ref.mounted) return;
      if (action == HostFormPaymentConnectionAction.begin) {
        final uri = result.authorizationUri;
        if (uri == null || !await links.openExternal(uri)) {
          throw const ExternalActionException(
            'The payment authorization page could not open.',
          );
        }
        if (!ref.mounted) return;
        // Returning from a browser is not proof that OAuth or webhook setup succeeded.
        final latest = await repository.managePaymentConnection(
          organizerId: organizerId,
          action: HostFormPaymentConnectionAction.list,
        );
        if (!ref.mounted) return;
        state = AsyncData(HostFormPaymentSetupState(setup: latest));
      } else {
        final reread =
            action != HostFormPaymentConnectionAction.disconnect &&
            result.liveConnections.isNotEmpty;
        state = AsyncData(
          HostFormPaymentSetupState(
            setup: result,
            membershipsNotEnded: reread
                ? current.membershipsNotEnded
                : result.membershipsNotEnded,
          ),
        );
      }
    } catch (error) {
      if (ref.mounted) {
        state = AsyncData(
          HostFormPaymentSetupState(
            setup: current.setup,
            error: error,
            membershipsNotEnded: current.membershipsNotEnded,
          ),
        );
      }
    }
  }
}
