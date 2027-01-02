import 'dart:async';

import 'package:catch_host_app/organizer/payments/host_key_connection_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
    return CatchAsyncBoundary<HostKeyConnectionState>(
      value: ref.watch(controller),
      onRetry: () => ref.invalidate(controller),
      errorContext: AppErrorContext.payments,
      initialLoadTimeout: null,
      builder: (context, state) => HostKeyConnectionSection(
        provider: provider,
        state: state,
        canDisconnect: canDisconnect,
        onConnect: (key) => ref.read(controller.notifier).connect(key),
        onCheck: (id) => ref.read(controller.notifier).check(id),
        onDisconnect: (id) => ref.read(controller.notifier).disconnect(id),
        onRefresh: () => ref.read(controller.notifier).refresh(),
      ),
    );
  }
}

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

enum _KeyCommand { connect, check, disconnect, refresh }

class _HostKeyConnectionSectionState extends State<HostKeyConnectionSection> {
  final _key = TextEditingController();

  /// What was pressed last and for which account, so that control alone shows
  /// the work.
  (_KeyCommand, String?)? _pressed;

  bool _runs(_KeyCommand command, [String? id]) =>
      widget.state.pending && _pressed == (command, id);

  void _run(_KeyCommand command, VoidCallback act, [String? id]) {
    if (widget.state.pending) return;
    setState(() => _pressed = (command, id));
    act();
  }

  @override
  void initState() {
    super.initState();
    _key.addListener(_onKeyChanged);
  }

  @override
  void dispose() {
    _key
      ..removeListener(_onKeyChanged)
      ..dispose();
    super.dispose();
  }

  void _onKeyChanged() => setState(() {});

  void _connect() {
    final key = _key.text;
    if (key.trim().isEmpty) return;
    _run(_KeyCommand.connect, () {
      _key.clear();
      widget.onConnect(key);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final provider = hostKeyPaymentProviderLabel(l10n, widget.provider);
    final live = state.live;
    return CatchSection(
      title: l10n.hostKeyConnectionTitle(provider: provider),
      note: l10n.hostKeyConnectionIntroBody(provider: provider),
      children: [
        for (final connection in live) ...[
          CatchFactRow(
            label: l10n.hostKeyConnectionAccountTitle(provider: provider),
            value:
                '${hostKeyConnectionStatusLabel(l10n, connection)} · '
                '${connection.mode == OrganizerKeyConnectionMode.test ? l10n.hostFormPaymentTest : l10n.hostFormPaymentLive}',
            action: CatchRowEndAction(
              label: l10n.hostKeyConnectionCheck,
              busy: _runs(_KeyCommand.check, connection.connectionId),
              onPressed: () => _run(
                _KeyCommand.check,
                () => widget.onCheck(connection.connectionId),
                connection.connectionId,
              ),
            ),
          ),
          if (widget.canDisconnect)
            CatchLinkRow(
              title: l10n.hostFormPaymentDisconnect,
              destructive: true,
              busy: _runs(_KeyCommand.disconnect, connection.connectionId),
              onTap: () {
                if (state.pending) return;
                unawaited(
                  _confirmDisconnect(
                    context,
                    provider,
                    connection.connectionId,
                  ),
                );
              },
            ),
        ],
        if (state.needsNewKey)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            title: l10n.hostKeyConnectionNeedsKeyTitle,
            body: l10n.hostKeyConnectionNeedsKeyBody(provider: provider),
          ),
        if (live.isEmpty)
          CatchNotice.inline(
            tone: CatchNoticeTone.neutral,
            title: l10n.hostKeyConnectionNoAccountTitle(provider: provider),
            body: l10n.hostKeyConnectionNoAccountBody(provider: provider),
          ),
        CatchField.input(
          key: const ValueKey<String>('host-key-connection-secret'),
          title: l10n.hostKeyConnectionKeyLabel,
          contractExemption:
              'The provider connection callable validates the secret key.',
          controller: _key,
          inputVariant: CatchTextInputVariant.obscured,
          inputHint: l10n.hostKeyConnectionKeyHint,
          helperText: [
            l10n.hostKeyConnectionKeyHelp(provider: provider),
            if (live.isNotEmpty) l10n.hostKeyConnectionReplaceBody,
          ].join(' '),
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _connect(),
        ),
        CatchButton(
          key: const ValueKey<String>('host-key-connection-connect'),
          label: l10n.hostKeyConnectionConnect(provider: provider),
          fullWidth: true,
          status: _runs(_KeyCommand.connect)
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          onPressed: _key.text.trim().isEmpty ? null : _connect,
        ),
        if (state.error case final error?)
          if (error is OrganizerKeyRejectedException)
            CatchNotice.inline(
              body: l10n.hostKeyConnectionRejected(provider: provider),
              tone: CatchNoticeTone.warning,
            )
          else
            CatchLocalizedErrorState(
              error,
              context: AppErrorContext.payments,
              mode: CatchErrorStateMode.compact,
              onRetry: () => _run(_KeyCommand.refresh, widget.onRefresh),
            ),
      ],
    );
  }

  Future<void> _confirmDisconnect(
    BuildContext context,
    String provider,
    String id,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CatchDialog(
        title: l10n.hostFormPaymentDisconnect,
        actions: [
          CatchButton(
            label: l10n.coreCatchAdaptiveDialogVisiblecopyCancel,
            variant: CatchButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          CatchButton(
            label: l10n.hostFormPaymentDisconnect,
            variant: CatchButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
        child: CatchText(
          l10n.hostKeyConnectionDisconnectBody(provider: provider),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    _run(_KeyCommand.disconnect, () => widget.onDisconnect(id), id);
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
