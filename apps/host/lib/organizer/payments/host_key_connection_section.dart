import 'package:catch_host_app/organizer/payments/host_key_connection_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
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
    final title = context.l10n.hostKeyConnectionTitle(
      provider: hostKeyPaymentProviderLabel(context.l10n, provider),
    );
    return CatchAsyncBoundary<HostKeyConnectionState>(
      value: ref.watch(controller),
      onRetry: () => ref.invalidate(controller),
      errorContext: AppErrorContext.payments,
      initialLoadTimeout: null,
      loadingBuilder: (context) => CatchSection.loading(title: title),
      errorBuilder: (context, _, _, onRetry) => CatchSection.failed(
        title: title,
        message: context.l10n.loadFailedTheConnection,
        retryLabel: context.l10n.sharedActionTryAgain,
        onRetry: onRetry,
      ),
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

class _HostKeyConnectionSectionState extends State<HostKeyConnectionSection> {
  final _key = TextEditingController();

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

  bool get _canConnect => !widget.state.pending && _key.text.trim().isNotEmpty;

  void _connect() {
    if (!_canConnect) return;
    final key = _key.text;
    _key.clear();
    widget.onConnect(key);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final provider = hostKeyPaymentProviderLabel(l10n, widget.provider);
    final live = state.live;
    final pending = state.pending;
    final copy = catchFieldCopy(l10n);
    return CatchSection(
      title: l10n.hostKeyConnectionTitle(provider: provider),
      children: [
        CatchIndexRow(
          icon: CatchIcons.payment,
          title: l10n.hostKeyConnectionIntroTitle,
          titleMaxLines: 2,
          badge: CatchIndexRowBadge(
            label: state.ready
                ? l10n.hostsHostPaymentAccountCardVisiblecopyReady
                : state.needsNewKey
                ? l10n.hostKeyConnectionNeedsKey
                : l10n.hostsHostPaymentAccountCardVisiblecopyNotSetUp,
            tone: state.ready ? CatchBadgeTone.success : CatchBadgeTone.warning,
          ),
          body: l10n.hostKeyConnectionIntroBody(provider: provider),
          end: const CatchRowEnd.none(),
          onTap: null,
        ),
        for (final connection in live) ...[
          CatchField.read(
            copy: copy,
            title: l10n.hostKeyConnectionAccountTitle(provider: provider),
            body:
                '${hostKeyConnectionStatusLabel(l10n, connection)} · '
                '${connection.mode == OrganizerKeyConnectionMode.test ? l10n.hostFormPaymentTest : l10n.hostFormPaymentLive}',
            bodyMaxLines: 4,
          ),
          CatchField.action(
            copy: copy,
            title: l10n.hostKeyConnectionCheck,
            icon: CatchIcons.refresh,
            onTap: pending
                ? null
                : () => widget.onCheck(connection.connectionId),
          ),
          if (widget.canDisconnect)
            CatchField.action(
              copy: copy,
              title: l10n.hostFormPaymentDisconnect,
              onTap: pending
                  ? null
                  : () => _confirmDisconnect(
                      context,
                      provider,
                      connection.connectionId,
                    ),
            ),
        ],
        if (state.needsNewKey)
          CatchField.content(
            copy: copy,
            title: l10n.hostKeyConnectionNeedsKeyTitle,
            body: l10n.hostKeyConnectionNeedsKeyBody(provider: provider),
            bodyMaxLines: 12,
          ),
        if (live.isEmpty)
          CatchField.content(
            copy: copy,
            title: l10n.hostKeyConnectionNoAccountTitle(provider: provider),
            body: l10n.hostKeyConnectionNoAccountBody(provider: provider),
            bodyMaxLines: 12,
          ),
        CatchField.input(
          key: const ValueKey<String>('host-key-connection-secret'),
          copy: copy,
          title: l10n.hostKeyConnectionKeyLabel,
          contractExemption:
              'The provider connection callable validates the secret key.',
          controller: _key,
          inputVariant: CatchTextInputVariant.obscured,
          inputHint: l10n.hostKeyConnectionKeyHint,
          helperText: l10n.hostKeyConnectionKeyHelp(provider: provider),
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _connect(),
        ),
        CatchField.action(
          copy: copy,
          title: l10n.hostKeyConnectionConnect(provider: provider),
          body: live.isEmpty ? null : l10n.hostKeyConnectionReplaceBody,
          bodyMaxLines: 4,
          icon: CatchIcons.key,
          status: pending ? CatchFieldStatus.saving : CatchFieldStatus.idle,
          onTap: _canConnect ? _connect : null,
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
              onRetry: widget.onRefresh,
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
