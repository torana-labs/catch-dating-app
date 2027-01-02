import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/connection_card.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where an organizer without an account opens one.
// copy:allow-inline(The provider's own web address)
const _providerWebsite = 'razorpay.com';

/// What a payment connection reads as on its card.
String paymentsConnectionLabel(
  AppLocalizations l10n,
  HostPaymentConnectionState connection,
) => switch (connection) {
  HostPaymentConnectionState.ready => l10n.hostOrganizerPaymentAccountConnected,
  HostPaymentConnectionState.connecting =>
    l10n.hostOrganizerPaymentAccountConnecting,
  HostPaymentConnectionState.needsReconnect =>
    l10n.hostOrganizerPaymentAccountNeedsReconnect,
  HostPaymentConnectionState.notConnected =>
    l10n.hostOrganizerPaymentAccountNotConnected,
};

/// How its card colors that. An unfinished sign-in waits on the organizer.
HostConnectionStatus paymentsConnectionStatus(
  HostPaymentConnectionState connection,
) => switch (connection) {
  HostPaymentConnectionState.ready => HostConnectionStatus.connected,
  HostPaymentConnectionState.connecting => HostConnectionStatus.stepLeft,
  HostPaymentConnectionState.needsReconnect => HostConnectionStatus.broken,
  HostPaymentConnectionState.notConnected => HostConnectionStatus.notConnected,
};

/// The connection of the provider that connects by sign-in: whether guests
/// can pay the organizer, and the commands that fit where it stands.
class PaymentsSignInTile extends StatelessWidget {
  const PaymentsSignInTile({
    super.key,
    required this.provider,
    required this.state,
    required this.onConnection,
  });

  final CatalogPaymentProvider provider;
  final OrganizerPaymentsState state;
  final void Function(CatalogPaymentProvider, HostPaymentConnectionAction)
  onConnection;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final setup = state.setup;
    final error = state.connectionError;
    void send(HostPaymentConnectionAction action) =>
        onConnection(provider, action);

    if (setup == null) {
      return error == null
          ? HostConnectionCard.loading(
              title: l10n.hostPaymentConnectionAccountTitle(
                providerLabel: provider.label,
              ),
            )
          : CatchNotice.inline(
              body: l10n.hostOrganizerPaymentAccountFailed(
                providerLabel: provider.label,
              ),
              tone: CatchNoticeTone.warning,
              actions: [
                CatchNoticeAction.reload(
                  label: l10n.hostOrganizerRetry,
                  onPressed: () => send(HostPaymentConnectionAction.retry),
                ),
              ],
            );
    }
    final connection = setup.connectionState;
    final keyPrefix = 'payments-${provider.name}';
    final name = provider.label;
    HostConnectionCommand command(
      HostPaymentConnectionAction action,
      String label, {
      bool opensBrowser = false,
    }) => HostConnectionCommand(
      id: '$keyPrefix-${action.name}',
      label: label,
      opensBrowser: opensBrowser,
      // Only the button of the command that runs shows it; another waits for
      // it.
      running: switch (state.connectionRunning) {
        HostFormPaymentConnectionAction.begin =>
          action == HostPaymentConnectionAction.connect ||
              action == HostPaymentConnectionAction.reconnect,
        HostFormPaymentConnectionAction.list ||
        HostFormPaymentConnectionAction.refresh =>
          action == HostPaymentConnectionAction.refresh,
        HostFormPaymentConnectionAction.disconnect =>
          action == HostPaymentConnectionAction.disconnect,
        null => false,
      },
      onPressed: () => send(action),
    );
    final pending = state.connectionRunning != null;
    final card = switch (connection) {
      HostPaymentConnectionState.ready => (
        lines: [l10n.hostOrganizerPaymentAccountReadyBody(providerLabel: name)],
        command: null,
      ),
      HostPaymentConnectionState.connecting => (
        lines: [l10n.hostPayoutsProviderConnectingBody(providerLabel: name)],
        command: command(
          HostPaymentConnectionAction.reconnect,
          l10n.hostOrganizerPaymentAccountReconnect(providerLabel: name),
          opensBrowser: true,
        ),
      ),
      HostPaymentConnectionState.needsReconnect => (
        lines: [
          setup.authorizationRevoked
              ? l10n.hostOrganizerPaymentAccountRevokedBody(providerLabel: name)
              : l10n.hostPayoutsProviderReconnectBody(providerLabel: name),
        ],
        command: command(
          HostPaymentConnectionAction.reconnect,
          l10n.hostOrganizerPaymentAccountReconnect(providerLabel: name),
          opensBrowser: true,
        ),
      ),
      HostPaymentConnectionState.notConnected => (
        lines: [
          l10n.hostOrganizerPaymentAccountConnectBody(providerLabel: name),
          l10n.hostPayoutsProviderConnectHelp(providerLabel: name),
          l10n.hostPaymentsNoProviderAccount(
            providerLabel: name,
            providerWebsite: _providerWebsite,
          ),
        ],
        command: command(
          HostPaymentConnectionAction.connect,
          l10n.hostOrganizerPaymentAccountConnect(providerLabel: name),
          opensBrowser: true,
        ),
      ),
    };
    return HostConnectionCard(
      key: ValueKey<String>('$keyPrefix-card'),
      title: l10n.hostPaymentConnectionAccountTitle(providerLabel: name),
      status: pending
          ? HostConnectionStatus.checking
          : paymentsConnectionStatus(connection),
      statusLabel: pending
          ? l10n.hostPaymentConnectionWorking
          : paymentsConnectionLabel(l10n, connection),
      lines: setup.available
          ? [
              ...card.lines,
              if (!state.canDisconnect &&
                  connection != HostPaymentConnectionState.notConnected)
                l10n.hostOrganizerPaidOwnerDisconnects(owner: state.ownerName),
            ]
          : [l10n.hostOrganizerPaymentAccountUnavailable(providerLabel: name)],
      warnings: [
        // Nobody is charged in test mode, so the organizer must know.
        if (state.liveConnection?.mode == HostFormPaymentMode.test)
          l10n.hostFormPaymentTest,
        if (error != null)
          l10n.hostOrganizerPaymentAccountFailed(providerLabel: name),
      ],
      command: setup.available ? card.command : null,
      quietCommands: [
        if (setup.available && connection == HostPaymentConnectionState.ready)
          command(
            HostPaymentConnectionAction.refresh,
            l10n.hostOrganizerPaymentAccountRefresh,
          ),
        if (setup.available &&
            state.canDisconnect &&
            connection != HostPaymentConnectionState.notConnected)
          command(
            HostPaymentConnectionAction.disconnect,
            l10n.hostOrganizerPaymentAccountDisconnect,
          ),
      ],
    );
  }
}
