import 'dart:async';

import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/organizer/connection_card.dart';
import 'package:catch_host_app/organizer/payments_sign_in_tile.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// An account by how its number ends, as a host finds it at the provider.
String? _accountText(
  AppLocalizations l10n,
  HostFormPaymentConnection? account,
) => switch (account?.accountId) {
  final id? => l10n.hostFormPaymentAccountEnding(
    ending: id.length > 4 ? id.substring(id.length - 4) : id,
  ),
  null => null,
};

/// The form's fee and the payment account it collects through: the app's,
/// the organizer's own merchant account, or their sign-in connection.
///
/// Reads the organizer's payment setup (the same single account as
/// Payouts) and runs its connect, reconnect, refresh and disconnect
/// commands. Set up fee opens the fee sheet; the fee itself saves into the
/// draft through [onChanged], and Remove fee clears it.
class HostFormSettingsPaymentSection extends ConsumerWidget {
  const HostFormSettingsPaymentSection({
    super.key,
    required this.organizerId,
    required this.definition,
    required this.onChanged,
  });

  final String organizerId;
  final HostFormDefinition definition;
  final ValueChanged<HostFormPayment?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final provider = hostFormPaymentControllerProvider(organizerId);
    final value = catchAsyncStateFromAsyncValue(ref.watch(provider));
    final setup = value.value;
    if (setup == null) {
      return value.hasError
          ? CatchSection(
              title: l10n.hostFormPaymentTitle,
              children: [
                CatchLocalizedErrorBanner(
                  value.error!,
                  context: AppErrorContext.forms,
                  onRetry: () => ref.invalidate(provider),
                ),
              ],
            )
          : HostConnectionCard.loading(title: l10n.hostFormPaymentTitle);
    }
    final notifier = ref.read(provider.notifier);
    return HostFormFeeSection(
      state: setup,
      definition: definition,
      onChanged: onChanged,
      onConnect: () => unawaited(notifier.connect()),
      onReconnect: () => unawaited(notifier.reconnect()),
      onRefresh: () =>
          unawaited(notifier.refresh(definition.payment?.connectionId)),
      onDisconnect: (id) => unawaited(notifier.disconnect(id)),
    );
  }
}

/// The fee section drawn from a payment setup, as plain values.
class HostFormFeeSection extends StatelessWidget {
  const HostFormFeeSection({
    super.key,
    required this.state,
    required this.definition,
    required this.onChanged,
    required this.onConnect,
    required this.onReconnect,
    required this.onRefresh,
    required this.onDisconnect,
  });

  final HostFormPaymentSetupState state;
  final HostFormDefinition definition;
  final ValueChanged<HostFormPayment?> onChanged;
  final VoidCallback onConnect;

  /// Replaces a connection that cannot take payments.
  final VoidCallback onReconnect;
  final VoidCallback onRefresh;
  final ValueChanged<String> onDisconnect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fee = definition.payment;
    final setup = state.setup;
    final collection = setup.collection;
    final throughCatch = collection?.throughCatch ?? false;
    final ownMerchant = collection?.throughOwnMerchant ?? false;
    final oauth = collection == null || collection.throughOrganizer;
    final ready = [
      for (final connection in setup.connections)
        if (connection.ready &&
            (collection?.mode == null || connection.mode == collection!.mode))
          connection,
    ];
    final canCollect = throughCatch || ownMerchant
        ? collection!.ready
        : oauth &&
              setup.available &&
              (collection?.ready ?? true) &&
              ready.isNotEmpty;
    final phoneVerified =
        definition.identityPolicy == HostFormIdentityPolicy.phoneVerified;
    final provider = signInPaymentProvider.label;
    final running = state.running;
    final refreshing =
        running == HostFormPaymentConnectionAction.refresh ||
        running == HostFormPaymentConnectionAction.list;
    final accounts = oauth && setup.available;
    final account = setup.liveConnections.firstOrNull;
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        CatchSection(
          title: l10n.hostFormPaymentTitle,
          children: [
            // What stands in the way of a fee, or who takes it.
            if (!phoneVerified)
              CatchNotice.inline(
                title: l10n.hostFormIdentityLabel,
                body: l10n.hostFormPaymentPhoneRequired,
                tone: CatchNoticeTone.warning,
              ),
            if (throughCatch)
              CatchNotice.inline(
                title: l10n.hostFormPaymentCatchCollection,
                body: collection!.ready
                    ? l10n.hostFormPaymentCatchCollectionHelp
                    : l10n.hostFormPaymentCatchSetupRequired,
              )
            else if (ownMerchant)
              CatchNotice.inline(
                key: const ValueKey<String>('host-form-own-merchant'),
                title: l10n.hostFormPaymentOwnMerchantCollection,
                body: collection!.ready
                    ? l10n.hostFormPaymentOwnMerchantCollectionHelp
                    : l10n.hostFormPaymentOwnMerchantSetupRequired,
                tone: collection.ready
                    ? CatchNoticeTone.status
                    : CatchNoticeTone.warning,
              )
            else if (!accounts)
              CatchNotice.inline(
                key: const ValueKey<String>('host-form-payment-not-ready'),
                title: l10n.hostFormPaymentNotReadyTitle,
                body: !oauth
                    ? l10n.hostFormPaymentCollectionUnavailable
                    : l10n.hostFormPaymentUnavailable(providerLabel: provider),
              )
            else if (ready.isEmpty)
              CatchNotice.inline(
                body: l10n.hostFormPaymentConnectionRequired(
                  providerLabel: provider,
                ),
                tone: CatchNoticeTone.warning,
              ),
            CatchLinkRow(
              key: const ValueKey<String>('host-form-fee-edit'),
              title: fee == null
                  ? l10n.hostFormPaymentConfigure
                  : '${fee.amountText} · ${fee.description}',
              support: fee == null
                  ? l10n.hostFormPaymentHelp
                  : '${fee.refundPolicy}\n${l10n.hostFormPaymentPublishHelp}',
              onTap: canCollect && phoneVerified
                  ? () => unawaited(_edit(context, ready))
                  : null,
            ),
            if (!accounts) ...[
              if (state.error case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.forms,
                ),
              CatchLinkRow(
                key: const ValueKey<String>('host-form-payment-refresh'),
                title: l10n.hostFormPaymentRefresh,
                busy: refreshing,
                onTap: onRefresh,
              ),
            ],
            if (fee != null)
              CatchLinkRow(
                key: const ValueKey<String>('host-form-fee-remove'),
                title: l10n.hostFormPaymentRemove,
                destructive: true,
                onTap: () => onChanged(null),
              ),
          ],
        ),
        // The same single organizer account as Payouts: events, forms and
        // memberships all collect through it.
        if (accounts)
          HostConnectionCard(
            key: const ValueKey<String>('host-form-connection'),
            title: l10n.hostPaymentConnectionAccountTitle(
              providerLabel: provider,
            ),
            status: state.pending
                ? HostConnectionStatus.checking
                : paymentsConnectionStatus(setup.connectionState),
            statusLabel: state.pending
                ? l10n.hostPaymentConnectionWorking
                : paymentsConnectionLabel(l10n, setup.connectionState),
            accountDetail: _accountText(l10n, account),
            lines: [
              switch (setup.connectionState) {
                HostPaymentConnectionState.ready =>
                  account?.mode == HostFormPaymentMode.test
                      ? null
                      : l10n.hostFormPaymentLive,
                HostPaymentConnectionState.connecting =>
                  l10n.hostPayoutsProviderConnectingBody(
                    providerLabel: provider,
                  ),
                HostPaymentConnectionState.needsReconnect =>
                  l10n.hostPayoutsProviderReconnectBody(
                    providerLabel: provider,
                  ),
                HostPaymentConnectionState.notConnected =>
                  l10n.hostFormPaymentConnectHelp(providerLabel: provider),
              },
            ].nonNulls.toList(),
            warnings: [
              if (account?.mode == HostFormPaymentMode.test)
                l10n.hostFormPaymentTest,
              if (state.error case final error?)
                appErrorMessage(
                  error,
                  l10n: l10n,
                  context: AppErrorContext.forms,
                ),
            ],
            command: setup.connectionState == HostPaymentConnectionState.ready
                ? null
                : HostConnectionCommand(
                    id: account == null
                        ? 'host-form-connect'
                        : 'host-form-reconnect',
                    label: account == null
                        ? l10n.hostOrganizerPaymentAccountConnect(
                            providerLabel: provider,
                          )
                        : l10n.hostOrganizerPaymentAccountReconnect(
                            providerLabel: provider,
                          ),
                    opensBrowser: true,
                    running: running == HostFormPaymentConnectionAction.begin,
                    onPressed: account == null ? onConnect : onReconnect,
                  ),
            quietCommands: [
              HostConnectionCommand(
                id: 'host-form-payment-refresh',
                label: l10n.hostOrganizerPaymentAccountRefresh,
                running: refreshing,
                onPressed: onRefresh,
              ),
              if (account case final account?)
                HostConnectionCommand(
                  id: 'host-form-disconnect',
                  label: l10n.hostOrganizerPaymentAccountDisconnect,
                  running:
                      running == HostFormPaymentConnectionAction.disconnect,
                  onPressed: () => unawaited(
                    _confirmDisconnect(context, account.connectionId),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    List<HostFormPaymentConnection> ready,
  ) async {
    final fee = await showCatchBottomSheet<HostFormPayment>(
      context: context,
      builder: (_) => HostFormFeeSheet(
        payment: definition.payment,
        connections: ready,
        collectThroughCatch: state.setup.collection?.throughCatch ?? false,
        collectThroughOwnMerchant:
            state.setup.collection?.throughOwnMerchant ?? false,
        collectionMode: state.setup.collection?.mode,
        currency: state.setup.collection?.currency,
      ),
    );
    if (fee != null) onChanged(fee);
  }

  Future<void> _confirmDisconnect(BuildContext context, String id) async {
    final l10n = context.l10n;
    final confirmed = await showCatchAdaptiveDialog<bool>(
      context: context,
      title: l10n.hostFormPaymentDisconnect,
      message: l10n.hostFormPaymentDisconnectHelp,
      actions: [
        CatchDialogAction(
          label: l10n.coreCatchAdaptiveDialogVisiblecopyCancel,
          value: false,
          isDefault: true,
        ),
        CatchDialogAction(
          label: l10n.hostFormPaymentDisconnect,
          value: true,
          isDestructive: true,
        ),
      ],
    );
    if (confirmed == true) onDisconnect(id);
  }
}

/// The fee sheet: the account it collects through, the amount in rupees,
/// what it is for and the refund policy. Save returns the fee; it saves
/// nothing itself.
class HostFormFeeSheet extends StatefulWidget {
  const HostFormFeeSheet({
    super.key,
    required this.payment,
    required this.connections,
    this.collectThroughCatch = false,
    this.collectThroughOwnMerchant = false,
    this.collectionMode,
    this.currency,
  });

  final HostFormPayment? payment;

  /// Ready accounts the fee can collect through.
  final List<HostFormPaymentConnection> connections;

  /// Catch collects instead of an organizer account.
  final bool collectThroughCatch;

  /// The organizer's own merchant account from Getting paid collects;
  /// the server binds it, so the sheet offers no account choice.
  final bool collectThroughOwnMerchant;
  final HostFormPaymentMode? collectionMode;

  /// The currency the collection route charges; the fee is priced in it.
  final String? currency;

  bool get _fixedAccount => collectThroughCatch || collectThroughOwnMerchant;

  @override
  State<HostFormFeeSheet> createState() => _HostFormFeeSheetState();
}

class _HostFormFeeSheetState extends State<HostFormFeeSheet> {
  late String? _connectionId = widget._fixedAccount
      ? null
      : widget.connections.any(
          (c) => c.connectionId == widget.payment?.connectionId,
        )
      ? widget.payment!.connectionId
      : widget.connections.firstOrNull?.connectionId;
  late int? _amount = widget.payment?.amountPaise ?? 10000;
  late String? _description = widget.payment?.description;
  late String _refundPolicy = widget.payment?.refundPolicy ?? '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final amount = _amount;
    final CatchFieldLimits(:min!, :max!) = _feeLimits[_FeeField.amount]!;
    final currency =
        widget.currency ?? widget.payment?.currency ?? defaultCurrencyCode;
    final description = (_description ?? l10n.hostFormPaymentDescriptionDefault)
        .trim();
    final refund = _refundPolicy.trim();
    final canSave =
        (widget._fixedAccount || _connectionId != null) &&
        amount != null &&
        amount >= min &&
        amount <= max &&
        description.isNotEmpty &&
        refund.isNotEmpty;
    final selected = widget.connections
        .where((c) => c.connectionId == _connectionId)
        .firstOrNull;
    return CatchFormScope(
      limits: _feeLimits,
      child: CatchSheet.sections(
        [
          if (widget._fixedAccount)
            CatchSection(
              children: [
                CatchFactRow(
                  label: widget.collectThroughCatch
                      ? l10n.hostFormPaymentCatchCollection
                      : l10n.hostFormPaymentOwnMerchantCollection,
                  value: widget.collectionMode == HostFormPaymentMode.test
                      ? l10n.hostFormPaymentTest
                      : l10n.hostFormPaymentLive,
                ),
              ],
            ),
          CatchSection(
            children: [
              if (!widget._fixedAccount)
                CatchChoiceField<String>(
                  label: l10n.hostFormPaymentAccount(
                    providerLabel: signInPaymentProvider.label,
                  ),
                  value: _connectionId,
                  options: [
                    for (final connection in widget.connections)
                      CatchSelectionMenuItem(
                        value: connection.connectionId,
                        label:
                            _accountText(l10n, connection) ??
                            signInPaymentProvider.label,
                      ),
                  ],
                  help: selected == null
                      ? null
                      : selected.mode == HostFormPaymentMode.test
                      ? l10n.hostFormPaymentTest
                      : l10n.hostFormPaymentLive,
                  onChanged: (value) => setState(() => _connectionId = value),
                ),
              CatchMoneyField(
                key: const ValueKey<String>('host-form-fee-amount'),
                field: _FeeField.amount,
                label: l10n.hostFormPaymentAmount,
                currency: fieldCurrency(currency),
                amount: amount,
                onChanged: (amount) => setState(() => _amount = amount),
              ),
              CatchTextField(
                key: const ValueKey<String>('host-form-fee-description'),
                field: _FeeField.description,
                label: l10n.hostFormPaymentDescription,
                value: _description ?? l10n.hostFormPaymentDescriptionDefault,
                onChanged: (value) => setState(() => _description = value),
              ),
              CatchTextField.paragraph(
                key: const ValueKey<String>('host-form-fee-refund'),
                field: _FeeField.refundPolicy,
                label: l10n.hostFormPaymentRefundPolicy,
                value: _refundPolicy,
                help: l10n.hostFormPaymentRefundHelp,
                onChanged: (value) => setState(() => _refundPolicy = value),
              ),
            ],
          ),
        ],
        title: l10n.hostFormPaymentConfigure,
        subtitle: l10n.hostFormPaymentHelp,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-form-fee-save'),
          label: l10n.hostFormPaymentSave,
          onPressed: !canSave
              ? null
              : () => Navigator.of(context).pop(
                  HostFormPayment(
                    connectionId: _connectionId,
                    amountPaise: amount,
                    currency: currency,
                    description: description,
                    refundPolicy: refund,
                  ),
                ),
        ),
      ),
    );
  }
}

enum _FeeField { amount, description, refundPolicy }

final _feeLimits = <Object, CatchFieldLimits>{
  _FeeField.amount: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionPaymentAmountPaise
      .limits,
  _FeeField.description: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionPaymentDescription
      .limits,
  _FeeField.refundPolicy: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionPaymentRefundPolicy
      .limits,
};
