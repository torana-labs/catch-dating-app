import 'dart:async';

import 'package:catch_host_app/organizer/connection_card.dart';
import 'package:catch_host_app/organizer/payments/host_key_connection_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Payout setup for a provider the organizer connects with a secret key
/// (Khalti now, eSewa next): guest payments settle in the organizer's own
/// merchant account, never with Catch.
class HostKeyConnectionCard extends ConsumerWidget {
  const HostKeyConnectionCard({
    super.key,
    required this.organizerId,
    required this.provider,
    this.canDisconnect = true,
  });

  final String organizerId;
  final OrganizerKeyPaymentProvider provider;

  /// Only the owner disconnects an account.
  final bool canDisconnect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = hostKeyConnectionControllerProvider(
      organizerId,
      provider,
    );
    final l10n = context.l10n;
    final name = hostKeyPaymentProviderLabel(l10n, provider);
    final read = catchAsyncStateFromAsyncValue(ref.watch(controller));
    final state = read.value;
    if (state == null) {
      return read.error == null
          ? HostConnectionCard.loading(
              title: l10n.hostKeyConnectionTitle(provider: name),
            )
          : CatchNotice.inline(
              body: l10n.hostOrganizerPaymentAccountFailed(providerLabel: name),
              tone: CatchNoticeTone.warning,
              actions: [
                CatchNoticeAction.reload(
                  label: l10n.hostOrganizerRetry,
                  onPressed: () => ref.invalidate(controller),
                ),
              ],
            );
    }
    return HostKeyConnectionSection(
      provider: provider,
      state: state,
      canDisconnect: canDisconnect,
      onConnect: (key) => ref.read(controller.notifier).connect(key),
      onCheck: (id) => ref.read(controller.notifier).check(id),
      onDisconnect: (id) => ref.read(controller.notifier).disconnect(id),
      onRefresh: () => ref.read(controller.notifier).refresh(),
    );
  }
}

enum _KeyField { secret }

/// What each provider's key looks like, from the call that connects it.
Map<Object, CatchFieldLimits> _limitsFor(
  OrganizerKeyPaymentProvider provider,
) => switch (provider) {
  OrganizerKeyPaymentProvider.khalti => {
    _KeyField.secret: CatchContractConstraints
        .manageOrganizerKhaltiConnectionCallablePayloadSecretKey
        .limits
        .needed,
  },
};

/// The pasted key lives only in the obscured field until Connect, which
/// clears the field as it sends the key; it is never shown back.
class HostKeyConnectionSection extends StatefulWidget {
  const HostKeyConnectionSection({
    super.key,
    required this.provider,
    required this.state,
    required this.onConnect,
    required this.onCheck,
    required this.onDisconnect,
    required this.onRefresh,
    this.canDisconnect = true,
  });

  final OrganizerKeyPaymentProvider provider;

  /// Only the owner disconnects an account.
  final bool canDisconnect;
  final HostKeyConnectionState state;
  final ValueChanged<String> onConnect;
  final ValueChanged<String> onCheck;
  final ValueChanged<String> onDisconnect;
  final VoidCallback onRefresh;

  @override
  State<HostKeyConnectionSection> createState() =>
      _HostKeyConnectionSectionState();
}

class _HostKeyConnectionSectionState extends State<HostKeyConnectionSection> {
  String _key = '';

  /// Whether the typed key, which is sent without the spaces around it, looks
  /// like one of the provider's.
  bool get _keyFits {
    final pattern = _limitsFor(widget.provider)[_KeyField.secret]!.pattern!;
    return RegExp(pattern).hasMatch(_key.trim());
  }

  void _connect() {
    if (!_keyFits) return;
    final key = _key;
    setState(() => _key = '');
    widget.onConnect(key);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final provider = hostKeyPaymentProviderLabel(l10n, widget.provider);
    final title = l10n.hostKeyConnectionTitle(provider: provider);
    final intro = l10n.hostKeyConnectionIntroBody(provider: provider);
    final live = state.live;
    // The account's own commands, as the sign-in card shows its own.
    final working =
        state.running == HostKeyConnectionCommand.check ||
        state.running == HostKeyConnectionCommand.disconnect;
    final (String, String)? help = state.needsNewKey
        ? (
            l10n.hostKeyConnectionNeedsKeyTitle,
            l10n.hostKeyConnectionNeedsKeyBody(provider: provider),
          )
        : live.isEmpty
        ? (
            l10n.hostKeyConnectionNoAccountTitle(provider: provider),
            l10n.hostKeyConnectionNoAccountBody(provider: provider),
          )
        : null;
    return CatchFormScope(
      limits: _limitsFor(widget.provider),
      child: CatchStack(
        children: [
          if (live.isEmpty)
            HostConnectionCard(
              title: title,
              status: HostConnectionStatus.notConnected,
              statusLabel: l10n.hostOrganizerPaymentAccountNotConnected,
              lines: [intro],
            ),
          for (final connection in live)
            HostConnectionCard(
              key: ValueKey<String>(
                'host-key-connection-${connection.connectionId}',
              ),
              title: title,
              status: switch (connection.status) {
                _ when working => HostConnectionStatus.checking,
                OrganizerKeyConnectionStatus.ready =>
                  HostConnectionStatus.connected,
                OrganizerKeyConnectionStatus.needsAttention =>
                  HostConnectionStatus.broken,
                OrganizerKeyConnectionStatus.connecting ||
                OrganizerKeyConnectionStatus.disconnected =>
                  HostConnectionStatus.checking,
              },
              statusLabel: working
                  ? l10n.hostPaymentConnectionWorking
                  : hostKeyConnectionStatusLabel(l10n, connection),
              lines: [
                intro,
                if (connection.ready &&
                    connection.mode == OrganizerKeyConnectionMode.live)
                  l10n.hostFormPaymentLive,
              ],
              warnings: [
                // Nobody is charged in test mode, so the organizer must know.
                if (connection.mode == OrganizerKeyConnectionMode.test)
                  l10n.hostFormPaymentTest,
              ],
              quietCommands: [
                HostConnectionCommand(
                  id: 'host-key-connection-check',
                  label: l10n.hostKeyConnectionCheck,
                  running: state.running == HostKeyConnectionCommand.check,
                  onPressed: () => widget.onCheck(connection.connectionId),
                ),
                if (widget.canDisconnect)
                  HostConnectionCommand(
                    id: 'host-key-connection-disconnect',
                    label: l10n.hostFormPaymentDisconnect,
                    running:
                        state.running == HostKeyConnectionCommand.disconnect,
                    onPressed: () => unawaited(
                      _confirmDisconnect(
                        context,
                        provider,
                        connection.connectionId,
                      ),
                    ),
                  ),
              ],
            ),
          if (help case (final title, final body)?)
            CatchNotice.inline(
              title: title,
              body: body,
              tone: state.needsNewKey
                  ? CatchNoticeTone.warning
                  : CatchNoticeTone.neutral,
            ),
          CatchTextField(
            key: const ValueKey<String>('host-key-connection-secret'),
            field: _KeyField.secret,
            label: l10n.hostKeyConnectionKeyLabel,
            mode: CatchTextFieldMode.secret,
            example: l10n.hostKeyConnectionKeyHint,
            help: [
              l10n.hostKeyConnectionKeyHelp(provider: provider),
              if (live.isNotEmpty) l10n.hostKeyConnectionReplaceBody,
            ].join(' '),
            error: _key.trim().isEmpty || _keyFits
                ? null
                : l10n.hostKeyConnectionNotAKey(provider: provider),
            value: _key,
            onChanged: (key) => setState(() => _key = key),
            onDone: (_) => _connect(),
          ),
          if (state.error case final error?)
            if (error is OrganizerKeyRejectedException)
              CatchNotice.inline(
                body: l10n.hostKeyConnectionRejected(provider: provider),
                tone: CatchNoticeTone.danger,
              )
            else
              CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.payments,
                onRetry: widget.onRefresh,
              ),
          CatchButton(
            key: const ValueKey<String>('host-key-connection-connect'),
            label: l10n.hostKeyConnectionConnect(provider: provider),
            // A working account needs nothing more.
            variant: state.ready
                ? CatchButtonVariant.secondary
                : CatchButtonVariant.primary,
            fullWidth: true,
            status: state.running == HostKeyConnectionCommand.connect
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: _keyFits ? _connect : null,
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDisconnect(
    BuildContext context,
    String provider,
    String id,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showCatchAdaptiveDialog<bool>(
      context: context,
      title: l10n.hostOrganizerPaymentAccountDisconnectTitle(
        providerLabel: provider,
      ),
      message: l10n.hostKeyConnectionDisconnectBody(provider: provider),
      actions: [
        CatchDialogAction(label: l10n.hostOrganizerCancel, value: false),
        CatchDialogAction(
          label: l10n.hostOrganizerPaymentAccountDisconnect,
          value: true,
          isDestructive: true,
        ),
      ],
    );
    if (confirmed == true) widget.onDisconnect(id);
  }
}

/// The provider's brand name, from l10n so every generic string takes it as
/// a variable.
String hostKeyPaymentProviderLabel(
  AppLocalizations l10n,
  OrganizerKeyPaymentProvider provider,
) => switch (provider) {
  OrganizerKeyPaymentProvider.khalti => l10n.hostKeyConnectionProviderKhalti,
};

String hostKeyConnectionStatusLabel(
  AppLocalizations l10n,
  OrganizerKeyConnection connection,
) => switch (connection.status) {
  OrganizerKeyConnectionStatus.connecting => l10n.hostKeyConnectionChecking,
  OrganizerKeyConnectionStatus.ready => l10n.hostFormPaymentReady,
  OrganizerKeyConnectionStatus.needsAttention => l10n.hostKeyConnectionNeedsKey,
  OrganizerKeyConnectionStatus.disconnected => l10n.hostFormPaymentDisconnected,
};
