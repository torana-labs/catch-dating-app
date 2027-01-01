import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/connection_card.dart';
import 'package:catch_host_app/organizer/payments_sign_in_tile.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Getting paid: one connection card per provider the organizer can connect,
/// best fit first, then the organizer's own payment details.
class OrganizerPaymentsBody extends StatelessWidget {
  const OrganizerPaymentsBody({
    super.key,
    required this.state,
    required this.onConnection,
    required this.details,
    this.keyConnection,
  });

  final OrganizerPaymentsState state;

  /// The organizer's own payment details, which save on their own.
  final Widget details;

  /// The connect entry point every connection card sends its commands to,
  /// with its provider (#2955).
  final void Function(
    CatalogPaymentProvider provider,
    HostPaymentConnectionAction action,
  )
  onConnection;

  /// Builds the connection card of each provider in [state] that connects
  /// by key; none shows without it.
  final Widget Function(OrganizerKeyPaymentProvider provider)? keyConnection;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // The account at the market's provider that onboards it on its own
    // hosted pages (Stripe Connect): where it stands, read from the
    // provider, and the commands that open or resume onboarding and read it
    // again. The state holds one such account, so one card shows it.
    final onboarding = state.providers
        .where(
          (provider) =>
              hostPaymentConnectPath(provider) ==
              HostPaymentConnectPath.onboarding,
        )
        .firstOrNull;
    final Widget? onboardingCard;
    if (onboarding == null) {
      onboardingCard = null;
    } else {
      final connection = state.connectionOf(onboarding);
      final error = state.onboardedError;
      final pending = state.onboardedPending;
      final keyPrefix = 'payments-${onboarding.name}';
      final title = l10n.hostPaymentConnectionAccountTitle(
        providerLabel: onboarding.label,
      );
      void send(HostPaymentConnectionAction action) =>
          onConnection(onboarding, action);
      onboardingCard = switch (connection) {
        null when error == null => HostConnectionCard.loading(title: title),
        null => CatchNotice.inline(
          key: ValueKey<String>('$keyPrefix-unreadable'),
          body: l10n.hostOrganizerPaymentAccountFailed(
            providerLabel: onboarding.label,
          ),
          tone: CatchNoticeTone.warning,
          actions: [
            CatchNoticeAction.reload(
              label: l10n.hostOrganizerRetry,
              onPressed: () => send(HostPaymentConnectionAction.retry),
            ),
          ],
        ),
        final connection => HostConnectionCard(
          key: ValueKey<String>('$keyPrefix-card'),
          title: title,
          status: pending
              ? HostConnectionStatus.checking
              : paymentsConnectionStatus(connection),
          statusLabel: pending
              ? l10n.hostPaymentConnectionWorking
              : paymentsConnectionLabel(l10n, connection),
          lines: [
            connection == HostPaymentConnectionState.ready
                ? l10n.hostOrganizerPaymentAccountReadyBody(
                    providerLabel: onboarding.label,
                  )
                : l10n.hostOrganizerPaymentAccountConnectBody(
                    providerLabel: onboarding.label,
                  ),
          ],
          warnings: [
            if (error != null)
              l10n.hostOrganizerPaymentAccountFailed(
                providerLabel: onboarding.label,
              ),
          ],
          // Onboarding opens, or resumes where the organizer left it, until
          // the provider reports the account ready.
          command: connection == HostPaymentConnectionState.ready
              ? null
              : HostConnectionCommand(
                  id: '$keyPrefix-connect',
                  label: l10n.hostKeyConnectionConnect(
                    provider: onboarding.label,
                  ),
                  opensBrowser: true,
                  running: pending,
                  onPressed: () => send(
                    connection == HostPaymentConnectionState.notConnected
                        ? HostPaymentConnectionAction.connect
                        : HostPaymentConnectionAction.reconnect,
                  ),
                ),
          quietCommands: [
            if (connection != HostPaymentConnectionState.notConnected)
              HostConnectionCommand(
                id: '$keyPrefix-refresh',
                label: l10n.hostOrganizerPaymentAccountRefresh,
                running:
                    pending && connection == HostPaymentConnectionState.ready,
                onPressed: pending
                    ? null
                    : () => send(HostPaymentConnectionAction.refresh),
              ),
          ],
        ),
      };
    }
    return CatchPageBody.screen(
      children: [
        for (final provider in state.providers) ...[
          if (state.membershipsNotEnded > 0 &&
              hostPaymentConnectPath(provider) == HostPaymentConnectPath.signIn)
            CatchNotice.inline(
              key: const ValueKey<String>('payments-memberships-not-ended'),
              tone: CatchNoticeTone.danger,
              body: l10n.hostOrganizerPaymentAccountMembersLeft(
                count: state.membershipsNotEnded,
                providerLabel: provider.label,
              ),
            ),
          ?switch (hostPaymentConnectPath(provider)) {
            HostPaymentConnectPath.signIn => PaymentsSignInTile(
              provider: provider,
              state: state,
              onConnection: onConnection,
            ),
            HostPaymentConnectPath.secretKey => switch ((
              keyConnection,
              hostKeyPaymentProvider(provider),
            )) {
              (final card?, final keyProvider?) => card(keyProvider),
              _ => null,
            },
            HostPaymentConnectPath.onboarding => onboardingCard,
            HostPaymentConnectPath.none => null,
          },
        ],
        details,
      ],
    );
  }
}
