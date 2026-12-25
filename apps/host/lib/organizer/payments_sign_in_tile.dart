import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where an organizer without an account opens one.
// copy:allow-inline(The provider's own web address)
const _providerWebsite = 'razorpay.com';

/// What a sign-in connection reads as, on its card and its Set up row.
String paymentsConnectionLabel(
  AppLocalizations l10n,
  HostPaymentConnectionState? connection,
) => switch (connection) {
  HostPaymentConnectionState.ready => l10n.hostOrganizerPaymentAccountConnected,
  HostPaymentConnectionState.connecting =>
    l10n.hostOrganizerPaymentAccountConnecting,
  HostPaymentConnectionState.needsReconnect =>
    l10n.hostOrganizerPaymentAccountNeedsReconnect,
  HostPaymentConnectionState.notConnected ||
  null => l10n.hostOrganizerPaymentAccountNotConnected,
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
    final connection = state.connectionOf(provider);
    final error = state.connectionError;
    void send(HostPaymentConnectionAction action) =>
        onConnection(provider, action);
    if (setup == null) {
      return error == null
          ? CatchSkeleton.content(
              child: CatchSurface(
                child: CatchText(
                  l10n.hostOrganizerPaymentAccountTitle,
                  variant: CatchTextVariant.titleRow,
                ),
              ),
            )
          : CatchNotice.inline(
              body: l10n.hostOrganizerPaymentAccountFailed(
                providerLabel: provider.label,
              ),
              tone: CatchNoticeTone.warning,
              action: CatchNoticeAction(
                label: l10n.hostOrganizerRetry,
                onPressed: () => send(HostPaymentConnectionAction.retry),
              ),
            );
    }
    final tone = switch (connection) {
      HostPaymentConnectionState.ready => CatchBadgeTone.success,
      HostPaymentConnectionState.connecting ||
      HostPaymentConnectionState.needsReconnect => CatchBadgeTone.warning,
      HostPaymentConnectionState.notConnected || null => CatchBadgeTone.neutral,
    };
    final pending = state.connectionPending;
    final keyPrefix = 'payments-${provider.name}';
    final CatchButton? button = !setup.available
        ? null
        : switch (connection) {
            HostPaymentConnectionState.ready => CatchButton(
              key: ValueKey<String>('$keyPrefix-refresh'),
              label: l10n.hostOrganizerPaymentAccountRefresh,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              status: pending
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: pending
                  ? null
                  : () => send(HostPaymentConnectionAction.refresh),
            ),
            HostPaymentConnectionState.notConnected || null => CatchButton(
              key: ValueKey<String>('$keyPrefix-connect'),
              label: l10n.hostOrganizerPaymentAccountConnect(
                providerLabel: provider.label,
              ),
              size: CatchButtonSize.sm,
              trailing: CatchIcon(CatchIcons.openExternal),
              status: pending
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: pending
                  ? null
                  : () => send(HostPaymentConnectionAction.connect),
            ),
            _ => CatchButton(
              key: ValueKey<String>('$keyPrefix-reconnect'),
              label: l10n.hostOrganizerPaymentAccountReconnect(
                providerLabel: provider.label,
              ),
              size: CatchButtonSize.sm,
              trailing: CatchIcon(CatchIcons.openExternal),
              status: pending
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: pending
                  ? null
                  : () => send(HostPaymentConnectionAction.reconnect),
            ),
          };
    // A ready account is disconnected from its Set up row; one that never
    // became ready, or stopped working, can be let go of here.
    final disconnect =
        setup.available &&
            (connection == HostPaymentConnectionState.connecting ||
                connection == HostPaymentConnectionState.needsReconnect)
        ? CatchButton(
            key: ValueKey<String>('$keyPrefix-disconnect'),
            label: l10n.hostOrganizerPaymentAccountDisconnect,
            variant: CatchButtonVariant.quiet,
            size: CatchButtonSize.sm,
            onPressed: pending
                ? null
                : () => send(HostPaymentConnectionAction.disconnect),
          )
        : null;
    final name = provider.label;
    final body = !setup.available
        ? [l10n.hostOrganizerPaymentAccountUnavailable(providerLabel: name)]
        : switch (connection) {
            HostPaymentConnectionState.ready => [
              l10n.hostOrganizerPaymentAccountReadyBody(providerLabel: name),
            ],
            HostPaymentConnectionState.connecting => [
              l10n.hostPayoutsProviderConnectingBody(providerLabel: name),
            ],
            HostPaymentConnectionState.needsReconnect => [
              setup.authorizationRevoked
                  ? l10n.hostOrganizerPaymentAccountRevokedBody(
                      providerLabel: name,
                    )
                  : l10n.hostPayoutsProviderReconnectBody(providerLabel: name),
            ],
            HostPaymentConnectionState.notConnected || null => [
              l10n.hostOrganizerPaymentAccountConnectBody(providerLabel: name),
              l10n.hostPayoutsProviderConnectHelp(providerLabel: name),
              l10n.hostPayoutsProviderNoAccountBody(
                providerLabel: name,
                providerWebsite: _providerWebsite,
              ),
            ],
          };
    return CatchSurface(
      key: ValueKey<String>('$keyPrefix-card'),
      child: CatchStack(
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            align: CatchStackAlign.center,
            wrap: true,
            children: [
              CatchText(
                l10n.hostOrganizerPaymentAccountTitle,
                variant: CatchTextVariant.titleRow,
              ),
              CatchBadge(
                label: paymentsConnectionLabel(l10n, connection),
                tone: tone,
                dot: true,
              ),
            ],
          ),
          for (final line in body)
            CatchText(line, variant: CatchTextVariant.bodySmall),
          // Nobody is charged in test mode, so the organizer must know.
          if (state.liveConnection?.mode == HostFormPaymentMode.test)
            CatchNotice.inline(
              key: ValueKey<String>('$keyPrefix-test-mode'),
              body: l10n.hostFormPaymentTest,
              tone: CatchNoticeTone.warning,
            ),
          if (button != null)
            CatchStack(
              direction: CatchStackDirection.row,
              wrap: true,
              children: [button, ?disconnect],
            ),
          if (error != null)
            CatchNotice.inline(
              body: l10n.hostOrganizerPaymentAccountFailed(
                providerLabel: provider.label,
              ),
              tone: CatchNoticeTone.warning,
            ),
        ],
      ),
    );
  }
}
