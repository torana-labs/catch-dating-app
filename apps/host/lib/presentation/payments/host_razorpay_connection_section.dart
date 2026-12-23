import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where an organizer without an account opens one.
// copy:allow-inline(The provider's own web address)
const _providerWebsite = 'razorpay.com';

/// Organizer payout setup: the organizer connects their own Razorpay account,
/// so guest payments for events, forms and memberships settle there, never
/// with Catch. One connection serves all three.
class HostRazorpayConnectionCard extends ConsumerWidget {
  const HostRazorpayConnectionCard({
    super.key,
    required this.organizerId,
    this.routeAccountSetup,
  });

  final String organizerId;

  /// Catch-collected Route payout setup. Shown only when the payment routing
  /// policy explicitly selects `razorpayRoute`; never offered otherwise.
  final WidgetBuilder? routeAccountSetup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = hostFormPaymentControllerProvider(organizerId);
    return CatchAsyncBoundary<HostFormPaymentSetupState>(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      errorContext: AppErrorContext.payments,
      initialLoadTimeout: null,
      builder: (context, state) {
        final section = HostRazorpayConnectionSection(
          state: state,
          onConnect: () => ref.read(provider.notifier).connect(),
          onReconnect: () => ref.read(provider.notifier).reconnect(),
          onRefresh: () => ref.read(provider.notifier).refresh(),
          onDisconnect: (id) => ref.read(provider.notifier).disconnect(id),
        );
        final routeSetup = routeAccountSetup;
        if (routeSetup == null ||
            state.setup.collection?.throughCatch != true) {
          return section;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [section, routeSetup(context)],
        );
      },
    );
  }
}

class HostRazorpayConnectionSection extends StatelessWidget {
  const HostRazorpayConnectionSection({
    super.key,
    required this.state,
    required this.onConnect,
    required this.onReconnect,
    required this.onRefresh,
    required this.onDisconnect,
  });

  final HostFormPaymentSetupState state;
  final VoidCallback onConnect;
  final VoidCallback onReconnect;
  final VoidCallback onRefresh;
  final ValueChanged<String> onDisconnect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final setup = state.setup;
    final connections = setup.liveConnections;
    final connection = setup.connectionState;
    final ready = connection == HostPaymentConnectionState.ready;
    final needsReconnect =
        connection == HostPaymentConnectionState.needsReconnect;
    return CatchSection.fieldRows(
      title: l10n.hostsHostPaymentAccountCardTitlePayouts,
      trailing: CatchBadge.functional(
        label: ready
            ? l10n.hostsHostPaymentAccountCardVisiblecopyReady
            : needsReconnect
            ? l10n.hostPayoutsProviderNeedsReconnect
            : l10n.hostsHostPaymentAccountCardVisiblecopyNotSetUp,
        tone: ready ? CatchBadgeTone.success : CatchBadgeTone.warning,
      ),
      children: [
        CatchField.content(
          copy: catchFieldCopy(l10n),
          title: l10n.hostPayoutsProviderIntroTitle,
          body: l10n.hostPayoutsProviderIntroBody(
            providerLabel: signInPaymentProvider.label,
          ),
          bodyMaxLines: 12,
          icon: CatchIcons.payment,
        ),
        if (!setup.available)
          CatchField.content(
            copy: catchFieldCopy(l10n),
            title: l10n.hostFormPaymentConnect(
              providerLabel: signInPaymentProvider.label,
            ),
            body: l10n.hostPayoutsProviderUnavailable(
              providerLabel: signInPaymentProvider.label,
            ),
            bodyMaxLines: 12,
          )
        else ...[
          for (final connection in connections) ...[
            CatchField.read(
              copy: catchFieldCopy(l10n),
              title:
                  connection.accountId ??
                  l10n.hostFormPaymentConnect(
                    providerLabel: signInPaymentProvider.label,
                  ),
              body:
                  '${hostRazorpayConnectionStatusLabel(l10n, connection)} · '
                  '${connection.mode == HostFormPaymentMode.test ? l10n.hostFormPaymentTest : l10n.hostFormPaymentLive}',
              bodyMaxLines: 4,
            ),
            CatchField.action(
              copy: catchFieldCopy(l10n),
              title: l10n.hostFormPaymentDisconnect,
              onTap: state.pending
                  ? null
                  : () => _confirmDisconnect(context, connection.connectionId),
            ),
          ],
          // A connection that cannot take payments is replaced, not added to:
          // event checkout needs exactly one connected merchant.
          if (connections.isNotEmpty && !ready)
            CatchField.action(
              copy: catchFieldCopy(l10n),
              title: l10n.hostPayoutsProviderReconnectTitle(
                providerLabel: signInPaymentProvider.label,
              ),
              body: needsReconnect
                  ? l10n.hostPayoutsProviderReconnectBody(
                      providerLabel: signInPaymentProvider.label,
                    )
                  : l10n.hostPayoutsProviderConnectingBody(
                      providerLabel: signInPaymentProvider.label,
                    ),
              bodyMaxLines: 12,
              icon: CatchIcons.openExternal,
              status: state.pending
                  ? CatchFieldStatus.saving
                  : CatchFieldStatus.idle,
              onTap: state.pending ? null : onReconnect,
            ),
          // Event checkout needs exactly one connected merchant, so a second
          // connection is only offered after the current one is disconnected.
          if (connections.isEmpty) ...[
            CatchField.content(
              copy: catchFieldCopy(l10n),
              title: l10n.hostPayoutsProviderNoAccountTitle(
                providerLabel: signInPaymentProvider.label,
              ),
              body: l10n.hostPayoutsProviderNoAccountBody(
                providerLabel: signInPaymentProvider.label,
                providerWebsite: _providerWebsite,
              ),
              bodyMaxLines: 12,
            ),
            CatchField.content(
              copy: catchFieldCopy(l10n),
              title: l10n.hostPayoutsProviderPermissionsTitle,
              body: l10n.hostPayoutsProviderConnectHelp(
                providerLabel: signInPaymentProvider.label,
              ),
              bodyMaxLines: 20,
            ),
            CatchField.action(
              copy: catchFieldCopy(l10n),
              title: l10n.hostFormPaymentConnect(
                providerLabel: signInPaymentProvider.label,
              ),
              icon: CatchIcons.openExternal,
              status: state.pending
                  ? CatchFieldStatus.saving
                  : CatchFieldStatus.idle,
              onTap: state.pending ? null : onConnect,
            ),
          ],
        ],
        CatchField.action(
          copy: catchFieldCopy(l10n),
          title: l10n.hostFormPaymentRefresh,
          icon: CatchIcons.refresh,
          onTap: state.pending ? null : onRefresh,
        ),
        if (state.error case final error?)
          CatchLocalizedErrorState(
            error,
            context: AppErrorContext.payments,
            mode: CatchErrorStateMode.compact,
            onRetry: onRefresh,
          ),
      ],
    );
  }

  Future<void> _confirmDisconnect(BuildContext context, String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CatchDialog(
        title: context.l10n.hostFormPaymentDisconnect,
        actions: [
          CatchButton(
            label: context.l10n.coreCatchAdaptiveDialogVisiblecopyCancel,
            variant: CatchButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          CatchButton(
            label: context.l10n.hostFormPaymentDisconnect,
            variant: CatchButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
        child: CatchText(context.l10n.hostPayoutsProviderDisconnectHelp),
      ),
    );
    if (confirmed == true) onDisconnect(id);
  }
}

/// A `ready` status with a refresh or setup error still needs reconnecting.
String hostRazorpayConnectionStatusLabel(
  AppLocalizations l10n,
  HostFormPaymentConnection connection,
) => switch (connection.status) {
  HostFormPaymentConnectionStatus.connecting => l10n.hostFormPaymentConnecting,
  HostFormPaymentConnectionStatus.ready =>
    connection.ready
        ? l10n.hostFormPaymentReady
        : l10n.hostFormPaymentAttention(
            providerLabel: signInPaymentProvider.label,
          ),
  HostFormPaymentConnectionStatus.needsAttention =>
    l10n.hostFormPaymentAttention(providerLabel: signInPaymentProvider.label),
  HostFormPaymentConnectionStatus.disconnected =>
    l10n.hostFormPaymentDisconnected,
};
