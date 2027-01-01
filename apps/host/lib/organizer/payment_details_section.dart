import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/events/event_defaults_controller.dart';
import 'package:catch_host_app/events/event_defaults_pending_notice.dart';
import 'package:catch_host_app/events/event_defaults_saving.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/events/payment_qr_sheet.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's own payment details on Getting paid. It reads them with
/// the event defaults they are stored in, and saves through the same command.
class OrganizerPaymentDetailsSection extends ConsumerStatefulWidget {
  const OrganizerPaymentDetailsSection({
    super.key,
    required this.organizerId,
    this.marketCurrency = defaultCurrencyCode,
    this.journal = const ManagerEventSetupDefaultsJournal(),
  });

  final String organizerId;
  final String marketCurrency;

  /// Where an unconfirmed save waits; replaced in tests.
  final ManagerEventSetupDefaultsJournal journal;

  @override
  ConsumerState<OrganizerPaymentDetailsSection> createState() =>
      _OrganizerPaymentDetailsSectionState();
}

class _OrganizerPaymentDetailsSectionState
    extends ConsumerState<OrganizerPaymentDetailsSection>
    with HostEventDefaultsSaving {
  @override
  String get defaultsOrganizerId => widget.organizerId;

  @override
  ManagerEventSetupDefaultsJournal get defaultsJournal => widget.journal;

  @override
  Widget build(BuildContext context) {
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [HostEventCommands.defaultsMutation],
      errorContext: AppErrorContext.organizer,
    );
    return OrganizerPaymentDetailsSectionList(
      state: ref.watch(hostEventDefaultsControllerProvider(widget.organizerId)),
      marketCurrency: widget.marketCurrency,
      saving: ref.watch(HostEventCommands.defaultsMutation).isPending,
      onChange: saveDefaults,
      onCollectionMethods: saveCollectionMethods,
      onRetryUpdate: retryDefaultsSave,
      onRetry: () => ref.invalidate(
        managerEventSetupDefaultsViewProvider(widget.organizerId),
      ),
    );
  }
}

/// How guests usually pay, then where their money goes besides a connected
/// provider: the transfer address or QR, the payment link, the instructions
/// and the currency. Each change saves on its own; while one is on its way,
/// or could not be confirmed, the rest can only be read.
///
/// The payment link and the instructions show when the chosen way needs them
/// or when they are filled in; one row brings the others.
///
/// A new address or link is only saved after the host reads it back.
class OrganizerPaymentDetailsSectionList extends StatefulWidget {
  const OrganizerPaymentDetailsSectionList({
    super.key,
    required this.state,
    required this.onRetry,
    ValueChanged<ManagerEventSetupPreferences>? onChange,
    ValueChanged<OrganizerCollectionMethods>? onCollectionMethods,
    this.onRetryUpdate,
    this.saving = false,
    this.marketCurrency = defaultCurrencyCode,
  }) : onChange = saving || onRetryUpdate != null ? null : onChange,
       onCollectionMethods = saving || onRetryUpdate != null
           ? null
           : onCollectionMethods;

  final HostEventDefaultsState state;
  final VoidCallback onRetry;
  final ValueChanged<ManagerEventSetupPreferences>? onChange;

  /// Saves the collection methods with one changed and the others as read.
  final ValueChanged<OrganizerCollectionMethods>? onCollectionMethods;

  /// Sends again the save this phone could not confirm; null while there
  /// is none.
  final VoidCallback? onRetryUpdate;
  final bool saving;

  /// The currency of the organizer's market: which transfer method it
  /// offers, and what the currency field suggests.
  final String marketCurrency;

  @override
  State<OrganizerPaymentDetailsSectionList> createState() =>
      _OrganizerPaymentDetailsSectionListState();
}

class _OrganizerPaymentDetailsSectionListState
    extends State<OrganizerPaymentDetailsSectionList> {
  /// The host asked for the ways the chosen one doesn't need.
  bool _all = false;

  /// A field that was filled in stays once it is emptied, so it never goes
  /// from under the host's finger.
  bool _linkFilled = false;
  bool _instructionsFilled = false;

  HostEventDefaultsState get state => widget.state;
  ValueChanged<ManagerEventSetupPreferences>? get onChange => widget.onChange;
  ValueChanged<OrganizerCollectionMethods>? get onCollectionMethods =>
      widget.onCollectionMethods;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostEventDefaultsStatus.loading:
        return CatchSkeleton.content(
          child: OrganizerPaymentDetailsSectionList(
            state: const HostEventDefaultsState(
              status: HostEventDefaultsStatus.ready,
              preferences: ManagerEventSetupPreferences(),
            ),
            marketCurrency: widget.marketCurrency,
            onRetry: widget.onRetry,
          ),
        );
      case HostEventDefaultsStatus.error || HostEventDefaultsStatus.missing:
        return CatchSection(
          title: l10n.hostOrganizerPaidDetailsTitle,
          children: [
            CatchNotice.inline(
              key: const ValueKey<String>('payment-details-unreadable'),
              tone: CatchNoticeTone.warning,
              body: l10n.hostPaymentDetailsFailed,
              actions: [
                CatchNoticeAction.reload(
                  label: l10n.hostOrganizerRetry,
                  onPressed: widget.onRetry,
                ),
              ],
            ),
          ],
        );
      case HostEventDefaultsStatus.ready:
        break;
    }
    final preferences = state.preferences!;
    final copy = catchFieldCopy(l10n);
    final change = onChange;
    final link = state.collectionMethods.paymentLink;
    final linkUrl = link.enabled ? link.url : null;
    final chosen = preferences.collectionPreference;
    _linkFilled |= linkUrl != null;
    _instructionsFilled |= preferences.paymentInstructions != null;
    final showLink =
        _all || _linkFilled || chosen == EventCollectionPreference.reusablePage;
    final showInstructions =
        _all ||
        _instructionsFilled ||
        chosen == EventCollectionPreference.manualInstructions;
    // The server takes the methods of the organizer's country, and only one
    // of a country's methods has an address to save here.
    final marketRail = onlyTransferRailForCurrency(widget.marketCurrency);
    final rail = marketRail?.payeeLabel == null ? null : marketRail;
    final transfer = state.collectionMethods.localTransfer;
    final payee = transfer.enabled && transfer.rail == rail?.name
        ? transfer.payee
        : null;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        if (widget.onRetryUpdate case final retry?)
          HostEventDefaultsPendingNotice(
            key: const ValueKey<String>('payment-details-unresolved'),
            onRetry: widget.saving ? null : retry,
          ),
        CatchSection(
          title: l10n.hostEventsDefaultsHowGuestsPay,
          dividers: CatchSectionPlacement.spaced,
          footer: CatchText(
            l10n.hostEventsDefaultsHowGuestsPayBody,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          children: [
            for (final option in <EventCollectionPreference?>[
              EventCollectionPreference.catchCheckout,
              EventCollectionPreference.reusablePage,
              EventCollectionPreference.personalRequest,
              EventCollectionPreference.manualInstructions,
              null,
            ])
              CatchChoiceTile(
                key: ValueKey<String>(
                  option == null
                      ? 'event-defaults-clear-collection'
                      : 'host-event-defaults-${option.name}',
                ),
                variant: CatchChoiceTileVariant.row,
                title: _collectionTitle(l10n, option),
                subtitle: _collectionBody(l10n, option),
                selected: chosen == option,
                contractExemption:
                    'An organizer default committed by its own command.',
                // The chosen one stays bright; only a locked list dims.
                onTap: change == null
                    ? null
                    : () {
                        if (chosen == option) return;
                        change(
                          preferences.copyWith(collectionPreference: option),
                        );
                      },
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostOrganizerPaidDetailsTitle,
          children: [
            if (rail != null && rail.payeeIsQr) ...[
              CatchField.action(
                copy: copy,
                key: const ValueKey<String>('event-defaults-payment-qr'),
                title: rail.payeeLabel!,
                body: payee == null
                    ? l10n.hostPaymentQrEmpty
                    : switch (transferQrOwner(payee)) {
                        final name? => l10n.hostPaymentQrPays(name: name),
                        null => l10n.hostPaymentQrAdded,
                      },
                icon: CatchIcons.scanQr,
                onTap: onCollectionMethods == null
                    ? null
                    : () => _scanPayee(context, rail),
              ),
              if (payee != null)
                CatchField.action(
                  copy: copy,
                  key: const ValueKey<String>(
                    'event-defaults-payment-qr-remove',
                  ),
                  title: l10n.hostPaymentQrRemove,
                  body: l10n.hostPaymentQrRemoveBody,
                  icon: CatchIcons.delete,
                  onTap: onCollectionMethods == null
                      ? null
                      : () => _submitPayee(context, rail, ''),
                ),
            ] else if (rail != null)
              CatchField.input(
                copy: copy,
                key: ValueKey<String>('event-defaults-payee-$payee'),
                title: rail.payeeLabel!,
                contractExemption:
                    'The organizer transfer address; the whole collection '
                    'methods value is saved by its command.',
                initialValue: payee ?? '',
                inputHint: rail.payeeExample,
                helperText: l10n.hostsEventDefaultsPayeeNote,
                inputMode: onCollectionMethods == null
                    ? CatchTextInputMode.inactive
                    : CatchTextInputMode.editable,
                keyboardType: TextInputType.emailAddress,
                maxLength: 256,
                onValidate: (value) {
                  final trimmed = value?.trim() ?? '';
                  return trimmed.isEmpty || isTransferPayee(rail, trimmed)
                      ? null
                      : l10n.hostsEventDefaultsPayeeInvalid(
                          method: rail.payeeLabel!,
                          example: rail.payeeExample!,
                        );
                },
                onSubmitted: onCollectionMethods == null
                    ? null
                    : (value) => _submitPayee(context, rail, value),
              ),
            if (showLink)
              CatchField.input(
                copy: copy,
                key: ValueKey<String>('event-defaults-payment-link-$linkUrl'),
                title: l10n.hostsEventDefaultsPaymentLink,
                contractExemption:
                    'The organizer payment link; the whole collection '
                    'methods value is saved by its command.',
                initialValue: linkUrl ?? '',
                inputHint: l10n.hostsEventDefaultsReusablePageHint,
                helperText: l10n.hostsEventDefaultsReusablePagePrivacyNote,
                inputMode: onCollectionMethods == null
                    ? CatchTextInputMode.inactive
                    : CatchTextInputMode.editable,
                keyboardType: TextInputType.url,
                maxLength: 2048,
                onValidate: (value) {
                  final trimmed = value?.trim() ?? '';
                  return trimmed.isEmpty ||
                          isCanonicalPublicPaymentPageUrl(trimmed)
                      ? null
                      : l10n.hostsEventDefaultsInvalidReusablePage;
                },
                onSubmitted: onCollectionMethods == null
                    ? null
                    : (value) => _submitPaymentLink(context, value),
              ),
            if (showInstructions)
              CatchField.input(
                copy: copy,
                key: ValueKey<String>(
                  'event-defaults-instructions-${preferences.paymentInstructions}',
                ),
                title: l10n.hostsEventDefaultsPaymentInstructions,
                contractExemption:
                    'Organizer event default saved by its command.',
                initialValue: preferences.paymentInstructions ?? '',
                inputHint: l10n.hostsEventDefaultsPaymentInstructionsHint,
                inputMode: _inputMode,
                maxLines: 3,
                maxLength: 1000,
                onValidate: (value) => _tooLong(l10n, value),
                onSubmitted: change == null
                    ? null
                    : (value) {
                        final trimmed = value.trim();
                        if (trimmed.length > 1000) return;
                        change(
                          preferences.copyWith(
                            paymentInstructions: trimmed.isEmpty
                                ? null
                                : trimmed,
                          ),
                        );
                      },
              ),
            CatchField.input(
              copy: copy,
              key: ValueKey<String>(
                'event-defaults-currency-${preferences.currency}',
              ),
              title: l10n.hostsEventDefaultsCurrency,
              contractExemption:
                  'Organizer event default saved by its command.',
              initialValue: preferences.currency ?? '',
              inputHint: widget.marketCurrency,
              inputMode: _inputMode,
              maxLength: 3,
              textCapitalization: TextCapitalization.characters,
              onValidate: (value) {
                final normalized = value?.trim().toUpperCase() ?? '';
                return normalized.isEmpty || _currency.hasMatch(normalized)
                    ? null
                    : l10n.hostsEventDefaultsInvalidCurrency;
              },
              onSubmitted: change == null
                  ? null
                  : (value) {
                      final normalized = value.trim().toUpperCase();
                      if (normalized.isNotEmpty &&
                          !_currency.hasMatch(normalized)) {
                        return;
                      }
                      change(
                        preferences.copyWith(
                          currency: normalized.isEmpty ? null : normalized,
                        ),
                      );
                    },
            ),
          ],
        ),
        // Outlined fields have their own edges, so this row has its own box.
        if (!showLink || !showInstructions)
          CatchSection(
            more: CatchSectionMore(
              key: const ValueKey<String>('payment-details-all'),
              label: l10n.hostPaymentDetailsOther,
              onPressed: () => setState(() => _all = true),
            ),
            children: const [],
          ),
      ],
    );
  }

  Future<void> _submitPaymentLink(BuildContext context, String value) async {
    final save = onCollectionMethods;
    if (save == null) return;
    final l10n = context.l10n;
    final methods = state.collectionMethods;
    final current = methods.paymentLink;
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (current != PaymentLink.off) {
        save(methods.withPaymentLink(PaymentLink.off));
      }
      return;
    }
    if (!isCanonicalPublicPaymentPageUrl(trimmed)) return;
    if (current.enabled && current.url == trimmed) return;
    // Nothing is sent while the host decides: the replacement goes as one
    // revision-fenced save.
    final confirmed = await showCatchAdaptiveDialog<bool>(
      context: context,
      title: l10n.hostsEventDefaultsReusableConfirmTitle,
      message: l10n.hostsEventDefaultsReusableConfirmBody,
      actions: [
        CatchDialogAction(
          label: l10n.hostsEventDefaultsReusableConfirmCancel,
          value: false,
        ),
        CatchDialogAction(
          label: l10n.hostsEventDefaultsReusableConfirmAccept,
          value: true,
        ),
      ],
      barrierDismissible: false,
    );
    if (!context.mounted || confirmed != true) return;
    save(methods.withPaymentLink(PaymentLink.on(trimmed)));
  }

  /// Reads the organizer's own payment QR and saves the text inside it.
  Future<void> _scanPayee(
    BuildContext context,
    CatalogTransferRail rail,
  ) async {
    final text = await showHostPaymentQrSheet(context, rail);
    if (text == null || !context.mounted) return;
    await _submitPayee(context, rail, text);
  }

  /// Saves the organizer's own address on [rail]. Guests' money goes there
  /// and cannot be called back, so a new one is read back first.
  Future<void> _submitPayee(
    BuildContext context,
    CatalogTransferRail rail,
    String value,
  ) async {
    final save = onCollectionMethods;
    if (save == null) return;
    final l10n = context.l10n;
    final methods = state.collectionMethods;
    final current = methods.localTransfer;
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (current != LocalTransferMethod.off) {
        save(methods.withLocalTransfer(LocalTransferMethod.off));
      }
      return;
    }
    if (!isTransferPayee(rail, trimmed)) return;
    final next = LocalTransferMethod(
      enabled: true,
      rail: rail.name,
      payee: trimmed,
    );
    if (current == next) return;
    final confirmed = await showCatchAdaptiveDialog<bool>(
      context: context,
      title: l10n.hostsEventDefaultsPayeeConfirmTitle(method: rail.payeeLabel!),
      message: l10n.hostsEventDefaultsPayeeConfirmBody(
        payee: rail.payeeIsQr
            ? transferQrOwner(trimmed) ?? l10n.hostPaymentQrOwnerUnnamed
            : trimmed,
      ),
      actions: [
        CatchDialogAction(
          label: l10n.hostsEventDefaultsReusableConfirmCancel,
          value: false,
        ),
        CatchDialogAction(
          label: l10n.hostsEventDefaultsPayeeConfirmAccept,
          value: true,
        ),
      ],
      barrierDismissible: false,
    );
    if (!context.mounted || confirmed != true) return;
    save(methods.withLocalTransfer(next));
  }

  CatchTextInputMode get _inputMode => onChange == null
      ? CatchTextInputMode.inactive
      : CatchTextInputMode.editable;

  static final _currency = RegExp(r'^[A-Z]{3}$');

  static String? _tooLong(AppLocalizations l10n, String? value) =>
      value != null && value.trim().length > 1000
      ? l10n.hostsEventDefaultsTextTooLong
      : null;
}

String _collectionTitle(
  AppLocalizations l10n,
  EventCollectionPreference? option,
) {
  return switch (option) {
    EventCollectionPreference.catchCheckout => l10n.hostEventsDefaultsCheckout,
    EventCollectionPreference.reusablePage => l10n.hostEventsDefaultsPage,
    EventCollectionPreference.personalRequest => l10n.hostEventsDefaultsRequest,
    EventCollectionPreference.manualInstructions =>
      l10n.hostEventsDefaultsManual,
    null => l10n.hostsEventDefaultsClearCollection,
  };
}

String _collectionBody(
  AppLocalizations l10n,
  EventCollectionPreference? option,
) {
  return switch (option) {
    EventCollectionPreference.catchCheckout =>
      l10n.hostEventsDefaultsCheckoutBody,
    EventCollectionPreference.reusablePage => l10n.hostEventsDefaultsPageBody,
    EventCollectionPreference.personalRequest =>
      l10n.hostEventsDefaultsRequestBody,
    EventCollectionPreference.manualInstructions =>
      l10n.hostEventsDefaultsManualBody,
    null => l10n.hostPaymentChooseEachEventBody,
  };
}
