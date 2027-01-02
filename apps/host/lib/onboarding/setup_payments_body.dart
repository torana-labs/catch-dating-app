import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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

  /// The connections could not be read.
  failed,

  /// Connections are not open for this page.
  unavailable,

  /// The market's provider connects by key, from Getting paid.
  connectLater,

  /// The app cannot connect the market's provider yet.
  notInApp;

  /// The provider's sign-in can be opened from here.
  bool get canConnect => this == notConnected || this == needsReconnect;
}

/// Setup step three: the market's provider and where its connection stands,
/// what Catch costs, and why skipping is fine for free events. The dock under
/// it connects.
class HostSetupPaymentsBody extends StatelessWidget {
  const HostSetupPaymentsBody({
    super.key,
    required this.status,
    required this.providerLabel,
    this.salesFee = true,
    this.logoMissing = false,
    this.error,
    this.onRetry,
  });

  final HostSetupPayoutStatus status;

  /// The market's provider, as the payments catalog names it.
  final String providerLabel;

  /// Whether sales in the market's currency carry a fee, so what it costs is
  /// said.
  final bool salesFee;

  /// The page was just made, but its logo did not upload.
  final bool logoMissing;

  /// Why the connections could not be read, and how to read them again.
  final Object? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canConnect = status.canConnect;
    return CatchPageBody.sections([
      if (logoMissing)
        CatchNotice.inline(
          tone: CatchNoticeTone.warning,
          body: l10n.hostOnboardingLogoNotAdded,
        ),
      CatchSection(
        title: providerLabel,
        note: status == HostSetupPayoutStatus.connected
            ? l10n.hostOnboardingPaymentsConnected
            : null,
        children: switch (status) {
          HostSetupPayoutStatus.connectLater => [
            CatchText(
              l10n.hostPaymentConnectionSetupLater(
                providerLabel: providerLabel,
              ),
            ),
          ],
          HostSetupPayoutStatus.notInApp => [
            CatchText(
              l10n.hostPaymentConnectionNotInApp(providerLabel: providerLabel),
            ),
          ],
          _ => [
            CatchText(
              l10n.hostOnboardingPaymentsConnectBody(
                providerLabel: providerLabel,
              ),
            ),
            if (status == HostSetupPayoutStatus.connecting)
              CatchText(
                l10n.hostOnboardingPaymentsConnecting(
                  providerLabel: providerLabel,
                ),
              ),
            if (status == HostSetupPayoutStatus.unavailable)
              CatchText(
                l10n.hostOnboardingPaymentsUnavailable(
                  providerLabel: providerLabel,
                ),
              ),
            if (canConnect || status == HostSetupPayoutStatus.loading)
              CatchText(
                l10n.hostOnboardingPaymentsNoAccount,
                tone: CatchTextTone.secondary,
              ),
          ],
        },
      ),
      if (error case final error?)
        CatchLocalizedErrorBanner(
          error,
          title: l10n.hostOnboardingPaymentsFailed(
            providerLabel: providerLabel,
          ),
          context: AppErrorContext.payments,
          onRetry: onRetry,
        ),
      if (salesFee)
        CatchSection(
          title: l10n.hostOnboardingPaymentsCostsTitle,
          children: [
            CatchText(
              l10n.hostOnboardingPaymentsCostsBody,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
      if (canConnect)
        CatchNotice.inline(
          body: l10n.hostOnboardingPaymentsFreeNotice,
          tone: CatchNoticeTone.neutral,
        ),
    ], lane: CatchPageBodySize.reading);
  }
}
