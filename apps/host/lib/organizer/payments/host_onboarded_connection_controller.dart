import 'dart:async';

import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_payments/data/host_payment_account_repository.dart';
import 'package:catch_payments/data/payment_callable_responses.dart';
import 'package:catch_payments/domain/host_payment_account.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_onboarded_connection_controller.g.dart';

/// An organizer's account at a provider that onboards it on its own hosted
/// pages (Stripe Connect), as the server last read it from the provider.
@immutable
class HostOnboardedConnectionState {
  const HostOnboardedConnectionState({
    required this.connection,
    this.running,
    this.error,
  });

  /// Null when the organizer never started onboarding.
  final HostPaymentAccountConnection? connection;

  /// What is running, an onboarding link or a read, so only its own button
  /// shows it.
  final HostPaymentConnectionAction? running;

  /// The last command failed; [connection] is the one before it.
  final Object? error;

  /// Where the account stands, by the same rules as every provider's
  /// connection documents.
  HostPaymentConnectionState get connectionState =>
      HostPaymentConnectionState.fromConnections([
        if (connection case final connection?)
          (status: _documentStatus(connection), ready: connection.ready),
      ]);

  static HostFormPaymentConnectionStatus _documentStatus(
    HostPaymentAccountConnection connection,
  ) => connection.disconnected
      ? HostFormPaymentConnectionStatus.disconnected
      : switch (connection.status) {
          HostPaymentAccountConnectionStatus.connecting =>
            HostFormPaymentConnectionStatus.connecting,
          HostPaymentAccountConnectionStatus.ready =>
            HostFormPaymentConnectionStatus.ready,
          HostPaymentAccountConnectionStatus.needsAttention =>
            HostFormPaymentConnectionStatus.needsAttention,
          HostPaymentAccountConnectionStatus.disconnected =>
            HostFormPaymentConnectionStatus.disconnected,
        };
}

/// Reads an organizer's onboarded account through the provider's refresh
/// callable, which asks the provider and rewrites the connection document,
/// and opens the provider's hosted onboarding. Returning from the browser is
/// no proof onboarding finished, so the account is read again each time the
/// app comes back to the front until it is ready.
@riverpod
class HostOnboardedConnectionController
    extends _$HostOnboardedConnectionController {
  AppLifecycleListener? _returnListener;
  final _commands = WritesInTurn<void>();

  @override
  Future<HostOnboardedConnectionState> build(
    String organizerId,
    HostPaymentProvider provider,
  ) async {
    ref.onDispose(_stopWaiting);
    final repository = ref.read(hostPaymentAccountRepositoryProvider);
    return HostOnboardedConnectionState(connection: await _read(repository));
  }

  Future<HostPaymentAccountConnection?> _read(
    HostPaymentAccountRepository repository,
  ) async => (await repository.refreshStatus(
    organizerId: organizerId,
    provider: provider,
  )).connection;

  Future<void> refresh() {
    final repository = ref.read(hostPaymentAccountRepositoryProvider);
    return _run(HostPaymentConnectionAction.refresh, () => _read(repository));
  }

  /// Opens the provider's hosted onboarding, which the server starts or
  /// resumes for an account in [country] that defaults to [currency], then
  /// reads the account the server wrote for it.
  Future<void> connect({required String country, required String currency}) {
    final repository = ref.read(hostPaymentAccountRepositoryProvider);
    final links = ref.read(externalLinkControllerProvider);
    return _run(HostPaymentConnectionAction.connect, () async {
      final link = await repository.createOnboardingLink(
        organizerId: organizerId,
        provider: provider,
        country: country,
        defaultCurrency: currency,
      );
      if (!await links.openExternal(link.onboardingUrl)) {
        throw const ExternalActionException(
          'The payment onboarding page could not open.',
        );
      }
      _waitForReturn();
      return _read(repository);
    });
  }

  void _waitForReturn() {
    if (!ref.mounted) return;
    _returnListener ??= AppLifecycleListener(
      onResume: () => unawaited(refresh()),
    );
  }

  void _stopWaiting() {
    _returnListener?.dispose();
    _returnListener = null;
  }

  /// One command at a time: another waits for it, also when the page closes
  /// meanwhile.
  Future<void> _run(
    HostPaymentConnectionAction action,
    Future<HostPaymentAccountConnection?> Function() command,
  ) {
    final open = ref.keepAlive();
    return _commands
        .run(() => _runNow(action, command), action: action)
        .whenComplete(open.close);
  }

  Future<void> _runNow(
    HostPaymentConnectionAction action,
    Future<HostPaymentAccountConnection?> Function() command,
  ) async {
    final current = state.asData?.value;
    if (current == null) return;
    state = AsyncData(
      HostOnboardedConnectionState(
        connection: current.connection,
        running: action,
      ),
    );
    try {
      final connection = await command();
      if (!ref.mounted) return;
      final next = HostOnboardedConnectionState(connection: connection);
      if (next.connectionState == HostPaymentConnectionState.ready) {
        _stopWaiting();
      }
      state = AsyncData(next);
    } catch (error) {
      if (!ref.mounted) return;
      state = AsyncData(
        HostOnboardedConnectionState(
          connection: current.connection,
          error: error,
        ),
      );
    }
  }
}
