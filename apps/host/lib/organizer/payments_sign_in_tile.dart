import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The connection of the provider that connects by sign-in: whether guests
/// can pay the organizer, and the one command that moves it on.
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
    final (label, tone) = switch (connection) {
      HostPaymentConnectionState.ready => (
        l10n.hostOrganizerPaymentAccountConnected,
        CatchBadgeTone.success,
      ),
      HostPaymentConnectionState.connecting => (
        l10n.hostOrganizerPaymentAccountConnecting,
        CatchBadgeTone.warning,
      ),
      HostPaymentConnectionState.needsReconnect => (
        l10n.hostOrganizerPaymentAccountNeedsReconnect,
        CatchBadgeTone.warning,
      ),
      HostPaymentConnectionState.notConnected || null => (
        l10n.hostOrganizerPaymentAccountNotConnected,
        CatchBadgeTone.neutral,
      ),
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
    return CatchSurface(
      key: ValueKey<String>('$keyPrefix-card'),
      child: CatchStack(
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            align: CatchStackAlign.center,
            children: [
              Flexible(
                child: CatchText(
                  l10n.hostOrganizerPaymentAccountTitle,
                  variant: CatchTextVariant.titleRow,
                ),
              ),
              CatchBadge(label: label, tone: tone, dot: true),
            ],
          ),
          CatchText(
            !setup.available
                ? l10n.hostOrganizerPaymentAccountUnavailable(
                    providerLabel: provider.label,
                  )
                : connection == HostPaymentConnectionState.ready
                ? l10n.hostOrganizerPaymentAccountReadyBody(
                    providerLabel: provider.label,
                  )
                : setup.authorizationRevoked
                ? l10n.hostOrganizerPaymentAccountRevokedBody(
                    providerLabel: provider.label,
                  )
                : l10n.hostOrganizerPaymentAccountConnectBody(
                    providerLabel: provider.label,
                  ),
            variant: CatchTextVariant.bodySmall,
          ),
          if (button != null)
            CatchStack(direction: CatchStackDirection.row, children: [button]),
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
