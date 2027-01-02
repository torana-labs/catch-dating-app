import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where the page's payment connection stands, as payouts reads it.
enum HostSetupPayoutStatus {
  /// The connection list is still being read.
  loading,
  notConnected,

  /// The provider has the request; the connection is not live yet.
  connecting,
  connected,

  /// An old connection can no longer take payments.
  needsReconnect,

  /// Connections are not open for this page.
  unavailable,

  /// The market's provider connects by key, from Getting paid.
  connectLater,

  /// The app cannot connect the market's provider yet.
  notInApp,
}

/// Setup step three: connect the market's provider, what Catch costs, and
/// why skipping is fine for free events. Razorpay, the provider that
/// connects here by sign-in, keeps its own copy.
class HostSetupPaymentsBody extends StatelessWidget {
  const HostSetupPaymentsBody({
    super.key,
    required this.status,
    required this.pending,
    required this.onConnect,
    required this.providerLabel,
    this.error,
  });

  final HostSetupPayoutStatus status;

  /// The market's provider, as the payments catalog names it.
  final String providerLabel;

  /// A connect request is in flight.
  final bool pending;
  final VoidCallback onConnect;

  /// Why the last connect request failed.
  final String? error;

  /// Skipping is only offered while nothing is connected or on its way.
  bool get _offersSkip => switch (status) {
    HostSetupPayoutStatus.loading ||
    HostSetupPayoutStatus.connecting ||
    HostSetupPayoutStatus.connected => false,
    HostSetupPayoutStatus.notConnected ||
    HostSetupPayoutStatus.needsReconnect ||
    HostSetupPayoutStatus.unavailable ||
    HostSetupPayoutStatus.connectLater ||
    HostSetupPayoutStatus.notInApp => true,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final connectLabel = status == HostSetupPayoutStatus.needsReconnect
        ? l10n.hostOnboardingPaymentsReconnect(providerLabel: providerLabel)
        : l10n.hostOnboardingPaymentsConnect(providerLabel: providerLabel);
    final canConnect =
        !pending &&
        (status == HostSetupPayoutStatus.notConnected ||
            status == HostSetupPayoutStatus.needsReconnect);
    final elsewhere = switch (status) {
      HostSetupPayoutStatus.connectLater =>
        l10n.hostPaymentConnectionSetupLater(providerLabel: providerLabel),
      HostSetupPayoutStatus.notInApp => l10n.hostPaymentConnectionNotInApp(
        providerLabel: providerLabel,
      ),
      _ => null,
    };
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchSurface(
          block: CatchSurfaceBlock.spotlight,
          color: CatchSurfaceColor.courts,
          child: CatchStack(
            align: CatchStackAlign.start,
            children: [
              CatchText(
                elsewhere == null
                    ? l10n.hostOnboardingPaymentsConnectTitle(
                        providerLabel: providerLabel,
                      )
                    : l10n.hostPaymentConnectionSetupTitle(
                        providerLabel: providerLabel,
                      ),
                variant: CatchTextVariant.displaySm,
              ),
              CatchText(
                elsewhere ??
                    l10n.hostOnboardingPaymentsConnectBody(
                      providerLabel: providerLabel,
                    ),
              ),
              if (elsewhere == null)
                switch (status) {
                  HostSetupPayoutStatus.connected => CatchBadge(
                    label: l10n.hostOnboardingPaymentsConnected,
                    tone: CatchBadgeTone.success,
                    icon: CatchIcons.success,
                  ),
                  HostSetupPayoutStatus.connecting => CatchText(
                    l10n.hostOnboardingPaymentsConnecting(
                      providerLabel: providerLabel,
                    ),
                    variant: CatchTextVariant.bodySmall,
                  ),
                  HostSetupPayoutStatus.unavailable => CatchText(
                    l10n.hostOnboardingPaymentsUnavailable(
                      providerLabel: providerLabel,
                    ),
                    variant: CatchTextVariant.bodySmall,
                  ),
                  _ => CatchButton(
                    key: const ValueKey<String>('host-setup-connect'),
                    label: connectLabel,
                    onPressed: canConnect ? onConnect : null,
                    size: CatchButtonSize.md,
                    status: pending || status == HostSetupPayoutStatus.loading
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    trailing: CatchIcon(
                      CatchIcons.openExternal,
                      size: CatchIconSize.md,
                    ),
                  ),
                },
              if (elsewhere == null &&
                  status != HostSetupPayoutStatus.connected)
                CatchText(
                  l10n.hostOnboardingPaymentsNoAccount,
                  variant: CatchTextVariant.bodySmall,
                ),
            ],
          ),
        ),
        if (error != null)
          CatchNotice.inline(body: error!, tone: CatchNoticeTone.danger),
        CatchSection(
          title: l10n.hostOnboardingPaymentsCostsTitle,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchText(
              l10n.hostOnboardingPaymentsCostsBody,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        if (_offersSkip)
          CatchNotice.inline(
            body: l10n.hostOnboardingPaymentsFreeNotice,
            tone: CatchNoticeTone.neutral,
          ),
      ],
    );
  }
}
