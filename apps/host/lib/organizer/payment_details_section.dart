import 'dart:async';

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
import 'package:catch_host_app/organizer/payment_detail_field.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/currency_field.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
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
    with HostEventDefaultsSaving, FormDraftKeeping {
  @override
  String get defaultsOrganizerId => widget.organizerId;

  @override
  ManagerEventSetupDefaultsJournal get defaultsJournal => widget.journal;

  /// The details typed and not saved yet, by their name.
  Map<String, String> _typed = const {};

  /// The names of those the last save took. Their draft stays until it went
  /// through, also once the page has closed.
  Set<String> _sending = const {};

  /// What the last save leaves the details as, for sending it again.
  Map<_PaymentField, String?> _lastSent = const {};

  @override
  void defaultsSaveEndedLater({required bool saved}) {
    if (!saved) return;
    unawaited(forgetDraft({for (final name in _sending) name: _typed[name]}));
  }

  @override
  Map<String, Object?>? get draftValues {
    final kept = {
      for (final MapEntry(:key, :value) in _typed.entries)
        if (_mine || !_sending.contains(key)) key: value,
    };
    return kept.isEmpty ? null : kept;
  }

  @override
  void restoreDraft(Map<String, Object?> values) {
    setState(
      () => _typed = {
        for (final MapEntry(:key, :value) in values.entries)
          if (value is String) key: value,
      },
    );
    _back = true;
    _tellBack();
  }

  /// What was typed last time came back and nobody has been told. It waits for
  /// what is saved: an answer that was lost may have saved it after all.
  bool _back = false;

  void _tellBack() {
    final state = ref.read(
      hostEventDefaultsControllerProvider(widget.organizerId),
    );
    if (!_back || state.status != HostEventDefaultsStatus.ready) return;
    // A save that is still on its way may take it.
    if (ref.read(HostEventCommands.defaultsMutation).isPending) return;
    _back = false;
    if (_PaymentField.values.every(
      (field) => switch (_typed[field.name]) {
        null => true,
        final typed => typed.trim() == _savedDetail(state, field),
      },
    )) {
      return;
    }
    showCatchNotice(context, context.l10n.hostDraftBack);
  }

  /// A save of this page's is on its way: others share the mutation.
  bool _mine = false;

  /// Why this page's last save failed, until the next one.
  Object? _failure;

  /// Runs [save], which leaves the details as [saved] says.
  void _send(
    bool Function() save, [
    Map<_PaymentField, String?> saved = const {},
  ]) {
    if (!save()) return;
    setState(() {
      _mine = true;
      _failure = null;
      _lastSent = saved;
      _sending = {
        for (final MapEntry(key: field, :value) in saved.entries)
          if (_typed[field.name]?.trim() == (value ?? '')) field.name,
      };
    });
    keepDraft();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(HostEventCommands.defaultsMutation, (previous, next) {
      if (next.isPending) return;
      if (!_mine) {
        // One sent before this page was last closed has its answer.
        if (previous?.isPending ?? false) {
          unawaited(reloadUnresolvedDefaults());
          if (retryDefaultsSave != null) {
            setState(() => _failure = failedMutationError(next));
          }
          _tellBack();
        }
        return;
      }
      setState(() {
        _mine = false;
        _failure = next.hasError ? failedMutationError(next) : null;
        if (next.hasError) _sending = const {};
      });
      keepDraft();
    });
    watchDraft('payment-details/${widget.organizerId}');
    final save = ref.watch(HostEventCommands.defaultsMutation);
    // What an earlier opening of this page sent is not unsure, only on its way.
    final retry = save.isPending && !_mine ? null : retryDefaultsSave;
    final defaults = hostEventDefaultsControllerProvider(widget.organizerId);
    ref.listen(defaults, (_, _) => _tellBack());
    return OrganizerPaymentDetailsSectionList(
      state: ref.watch(defaults),
      marketCurrency: widget.marketCurrency,
      saving: save.isPending,
      failure: save.hasError ? _failure : null,
      typed: _typed,
      onTyped: (typed) {
        setState(() {
          _sending = {
            for (final name in _sending)
              if (typed[name] == _typed[name]) name,
          };
          _typed = typed;
        });
        keepDraft();
      },
      onChange: (next) => _send(() => saveDefaults(next), {
        _PaymentField.instructions: next.paymentInstructions,
      }),
      onCollectionMethods: (next) => _send(() => saveCollectionMethods(next), {
        _PaymentField.payee: next.localTransfer.payee,
        _PaymentField.link: next.paymentLink.url,
      }),
      onRetryUpdate: retry == null
          ? null
          : () => _send(() {
              retry();
              return true;
            }, _lastSent),
      onRetry: () => ref.invalidate(
        managerEventSetupDefaultsViewProvider(widget.organizerId),
      ),
    );
  }
}

enum _PaymentField { payee, link, instructions }

/// What is saved for [field] now.
String _savedDetail(HostEventDefaultsState state, _PaymentField field) {
  final methods = state.collectionMethods;
  return switch (field) {
        _PaymentField.payee =>
          methods.localTransfer.enabled ? methods.localTransfer.payee : null,
        _PaymentField.link =>
          methods.paymentLink.enabled ? methods.paymentLink.url : null,
        _PaymentField.instructions => state.preferences?.paymentInstructions,
      } ??
      '';
}

/// As long as the save takes them; the address and the link have their own
/// checks.
const _limits = <Object, CatchFieldLimits>{
  _PaymentField.payee: CatchFieldLimits(maxLength: 256),
  _PaymentField.link: CatchFieldLimits(maxLength: 2048),
  _PaymentField.instructions: CatchFieldLimits(maxLength: 1000),
};

/// How guests usually pay, then where their money goes besides a connected
/// provider: the transfer address or QR, the payment link, the instructions
/// and the currency. Each change saves on its own; while one is on its way
/// the rest keeps its look and waits, and while one could not be confirmed the
/// rest can only be read.
///
/// The payment link and the instructions show when the chosen way needs them
/// or when they are filled in; one row brings the others.
///
/// A typed detail has its own Save. A new address or link is only saved after
/// the host reads it back.
class OrganizerPaymentDetailsSectionList extends StatefulWidget {
  const OrganizerPaymentDetailsSectionList({
    super.key,
    required this.state,
    required this.onRetry,
    ValueChanged<ManagerEventSetupPreferences>? onChange,
    ValueChanged<OrganizerCollectionMethods>? onCollectionMethods,
    this.onRetryUpdate,
    this.saving = false,
    this.failure,
    this.typed = const {},
    this.onTyped,
    this.marketCurrency = defaultCurrencyCode,
  }) : onChange = onRetryUpdate != null ? null : onChange,
       onCollectionMethods = onRetryUpdate != null ? null : onCollectionMethods;

  final HostEventDefaultsState state;
  final VoidCallback onRetry;
  final ValueChanged<ManagerEventSetupPreferences>? onChange;

  /// Saves the collection methods with one changed and the others as read.
  final ValueChanged<OrganizerCollectionMethods>? onCollectionMethods;

  /// Sends again the save this phone could not confirm; null while there
  /// is none.
  final VoidCallback? onRetryUpdate;
  final bool saving;

  /// Why the last change was not saved.
  final Object? failure;

  /// The details typed and not saved yet, by their name, kept by the page.
  final Map<String, String> typed;
  final ValueChanged<Map<String, String>>? onTyped;

  /// The currency of the organizer's market: which transfer method it
  /// offers, and the currency shown until one is chosen.
  final String marketCurrency;

  @override
  State<OrganizerPaymentDetailsSectionList> createState() =>
      _OrganizerPaymentDetailsSectionListState();
}

class _OrganizerPaymentDetailsSectionListState
    extends State<OrganizerPaymentDetailsSectionList> {
  late Map<String, String> _typed = widget.typed;

  /// The detail on its way.
  _PaymentField? _sending;

  void _type(_PaymentField field, String typed) {
    setState(() {
      _typed = {..._typed, field.name: typed};
      if (typed.trim() == _savedDetail(state, field)) _typed.remove(field.name);
    });
    widget.onTyped?.call(_typed);
  }

  @override
  void didUpdateWidget(OrganizerPaymentDetailsSectionList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.typed != widget.typed) _typed = widget.typed;
    final open = {
      for (final field in _PaymentField.values)
        if (_typed[field.name] case final typed?
            when typed.trim() != _savedDetail(state, field))
          field.name: typed,
    };
    // Once it is saved, what was typed follows what is saved.
    if (state.status == HostEventDefaultsStatus.ready &&
        open.length < _typed.length) {
      _typed = open;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onTyped?.call(open);
      });
    }
  }

  /// What was last saved is how guests pay, not one of the details under it.
  bool _ways = true;

  /// The host asked for the ways the chosen one doesn't need.
  bool _all = false;

  /// A field that was filled in stays once it is emptied, so it never goes
  /// from under the host's finger.
  bool _linkFilled = false;
  bool _instructionsFilled = false;

  HostEventDefaultsState get state => widget.state;
  ValueChanged<ManagerEventSetupPreferences>? get onChange =>
      switch (widget.onChange) {
        null => null,
        final save => (next) {
          if (widget.saving) return;
          _sending = null;
          _ways =
              next.collectionPreference !=
              state.preferences?.collectionPreference;
          save(next);
        },
      };
  ValueChanged<OrganizerCollectionMethods>? get onCollectionMethods =>
      switch (widget.onCollectionMethods) {
        null => null,
        final save => (next) {
          if (widget.saving) return;
          _ways = false;
          save(next);
        },
      };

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
    final change = onChange;
    final link = state.collectionMethods.paymentLink;
    final linkUrl = link.enabled ? link.url : null;
    final chosen = preferences.collectionPreference;
    _linkFilled |=
        linkUrl != null || _typed.containsKey(_PaymentField.link.name);
    _instructionsFilled |=
        preferences.paymentInstructions != null ||
        _typed.containsKey(_PaymentField.instructions.name);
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
    // Over the section that was being saved.
    final notice = switch ((widget.onRetryUpdate, widget.failure)) {
      (final retry?, final error) => HostEventDefaultsPendingNotice(
        key: const ValueKey<String>('payment-details-unresolved'),
        onRetry: retry,
        sending: widget.saving,
        error: error,
      ),
      (null, final error?) => CatchLocalizedErrorBanner(
        error,
        key: const ValueKey<String>('payment-details-failed'),
        context: AppErrorContext.organizer,
      ),
      (null, null) => null,
    };
    return CatchFormScope(
      limits: _limits,
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          if (_ways) ?notice,
          CatchSection(
            title: l10n.hostEventsDefaultsHowGuestsPay,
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
                CatchChoiceRow(
                  key: ValueKey<String>(
                    option == null
                        ? 'event-defaults-clear-collection'
                        : 'host-event-defaults-${option.name}',
                  ),
                  title: _collectionTitle(l10n, option),
                  support: _collectionBody(l10n, option),
                  selected: chosen == option,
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
          if (!_ways) ?notice,
          if (rail != null && rail.payeeIsQr)
            CatchSection(
              title: l10n.hostOrganizerPaidDetailsTitle,
              children: [
                CatchLinkRow(
                  key: const ValueKey<String>('event-defaults-payment-qr'),
                  title: rail.payeeLabel!,
                  support: payee == null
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
                  CatchLinkRow(
                    key: const ValueKey<String>(
                      'event-defaults-payment-qr-remove',
                    ),
                    title: l10n.hostPaymentQrRemove,
                    support: l10n.hostPaymentQrRemoveBody,
                    icon: CatchIcons.delete,
                    destructive: true,
                    onTap: onCollectionMethods == null
                        ? null
                        : () => _submitPayee(context, rail, ''),
                  ),
              ],
            ),
          CatchSection(
            title: rail != null && rail.payeeIsQr
                ? null
                : l10n.hostOrganizerPaidDetailsTitle,
            children: [
              if (rail != null && !rail.payeeIsQr)
                HostPaymentDetailField(
                  key: const ValueKey<String>('event-defaults-payee'),
                  field: _PaymentField.payee,
                  label: rail.payeeLabel!,
                  mode: CatchTextFieldMode.email,
                  value: payee ?? '',
                  typed: _typed['payee'] ?? payee ?? '',
                  onType: (typed) => _type(_PaymentField.payee, typed),
                  saving: widget.saving && _sending == _PaymentField.payee,
                  example: rail.payeeExample,
                  help: l10n.hostsEventDefaultsPayeeNote,
                  problem: (typed) => isTransferPayee(rail, typed)
                      ? null
                      : l10n.hostsEventDefaultsPayeeInvalid(
                          method: rail.payeeLabel!,
                          example: rail.payeeExample!,
                        ),
                  onSave: onCollectionMethods == null
                      ? null
                      : (typed) => _submitPayee(context, rail, typed),
                ),
              if (showLink)
                HostPaymentDetailField(
                  key: const ValueKey<String>('event-defaults-payment-link'),
                  field: _PaymentField.link,
                  label: l10n.hostsEventDefaultsPaymentLink,
                  mode: CatchTextFieldMode.web,
                  value: linkUrl ?? '',
                  typed: _typed['link'] ?? linkUrl ?? '',
                  onType: (typed) => _type(_PaymentField.link, typed),
                  saving: widget.saving && _sending == _PaymentField.link,
                  example: l10n.hostsEventDefaultsReusablePageHint,
                  help: l10n.hostsEventDefaultsReusablePagePrivacyNote,
                  problem: (typed) => isCanonicalPublicPaymentPageUrl(typed)
                      ? null
                      : l10n.hostsEventDefaultsInvalidReusablePage,
                  onSave: onCollectionMethods == null
                      ? null
                      : (typed) => _submitPaymentLink(context, typed),
                ),
              if (showInstructions)
                HostPaymentDetailField(
                  key: const ValueKey<String>('event-defaults-instructions'),
                  field: _PaymentField.instructions,
                  label: l10n.hostsEventDefaultsPaymentInstructions,
                  value: preferences.paymentInstructions ?? '',
                  typed:
                      _typed['instructions'] ??
                      preferences.paymentInstructions ??
                      '',
                  onType: (typed) => _type(_PaymentField.instructions, typed),
                  saving:
                      widget.saving && _sending == _PaymentField.instructions,
                  example: l10n.hostsEventDefaultsPaymentInstructionsHint,
                  onSave: change == null
                      ? null
                      : (typed) {
                          if (widget.saving) return;
                          change(
                            preferences.copyWith(
                              paymentInstructions: typed.isEmpty ? null : typed,
                            ),
                          );
                          _sending = _PaymentField.instructions;
                        },
                ),
              CurrencyField(
                key: const ValueKey<String>('event-defaults-currency'),
                label: l10n.hostsEventDefaultsCurrency,
                value: preferences.currency ?? widget.marketCurrency,
                onChanged: change == null
                    ? null
                    : (currency) =>
                          change(preferences.copyWith(currency: currency)),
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
      ),
    );
  }

  Future<void> _submitPaymentLink(BuildContext context, String value) async {
    final save = onCollectionMethods;
    if (save == null || widget.saving) return;
    final l10n = context.l10n;
    final methods = state.collectionMethods;
    final current = methods.paymentLink;
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (current != PaymentLink.off) {
        _sending = _PaymentField.link;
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
    _sending = _PaymentField.link;
    // A co-host may have changed the other method while this was open.
    save(state.collectionMethods.withPaymentLink(PaymentLink.on(trimmed)));
  }

  /// Reads the organizer's own payment QR and saves the text inside it.
  Future<void> _scanPayee(
    BuildContext context,
    CatalogTransferRail rail,
  ) async {
    if (widget.saving) return;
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
    if (save == null || widget.saving) return;
    final l10n = context.l10n;
    final methods = state.collectionMethods;
    final current = methods.localTransfer;
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (current != LocalTransferMethod.off) {
        _sending = _PaymentField.payee;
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
    _sending = _PaymentField.payee;
    // A co-host may have changed the other method while this was open.
    save(state.collectionMethods.withLocalTransfer(next));
  }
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
