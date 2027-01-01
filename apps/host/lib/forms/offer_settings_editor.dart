import 'dart:async';
import 'dart:math' as math;

import 'package:catch_events/data/private_event_preferences_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/forms/event_offer_preferences_controller.dart';
import 'package:catch_host_app/forms/offer_settings_section.dart';
import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_host_app/forms/offer_settings_unread_body.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The offer settings page, built as a decision: the host picks how guests
/// pay, sees only the fields that mode needs and reads how payment is
/// confirmed before saving. Edits stage on the event's offer-settings
/// editor; Save runs the server review and Apply commits what was reviewed.
class HostOfferSettingsEditor extends ConsumerStatefulWidget {
  const HostOfferSettingsEditor({
    super.key,
    required this.scope,
    required this.onBack,
    this.checkoutAvailable = false,
    this.eventName,
    this.marketCurrency = defaultCurrencyCode,
  });

  final EventEditorScope scope;

  /// The organizer's market currency: the default for a new paid offer.
  final String marketCurrency;
  final String? eventName;
  final VoidCallback onBack;

  /// Catch checkout needs verified provider activation; until then the
  /// mode shows but cannot be chosen.
  final bool checkoutAvailable;

  @override
  ConsumerState<HostOfferSettingsEditor> createState() =>
      _HostOfferSettingsEditorState();
}

class _HostOfferSettingsEditorState
    extends ConsumerState<HostOfferSettingsEditor> {
  EventPreferencesEditorState get _snapshot =>
      ref.read(eventOfferPreferencesControllerProvider(widget.scope));
  EventOfferPreferencesController get _controller =>
      ref.read(eventOfferPreferencesControllerProvider(widget.scope).notifier);

  HostOfferSettingsMode? _mode;
  bool _choosing = false;
  bool _hydrated = false;
  bool _reuseAttested = false;
  int? _validityMinutes;
  String _pageUrl = '';
  String _instructions = '';
  String _message = '';

  /// In [_currency]'s smallest coin.
  int? _amount;
  late String _currency = widget.marketCurrency;

  bool get _isPaid => _mode != null && _mode != HostOfferSettingsMode.free;

  EventCollectionPreference? get _collection => switch (_mode) {
    HostOfferSettingsMode.reusablePage =>
      EventCollectionPreference.reusablePage,
    HostOfferSettingsMode.personalRequest =>
      EventCollectionPreference.personalRequest,
    HostOfferSettingsMode.manualInstructions =>
      EventCollectionPreference.manualInstructions,
    HostOfferSettingsMode.catchCheckout =>
      EventCollectionPreference.catchCheckout,
    _ => null,
  };

  void _hydrate() {
    final resolved = _snapshot.resolvedValues;
    final amount = resolved['expectedAmountMinor'];
    final collection = resolved['collectionPreference'];
    if (amount is int && amount == 0) {
      _mode = HostOfferSettingsMode.free;
    } else if (collection is String) {
      _mode = hostOfferSettingsModeFor(collection);
    }
    if (amount is int && amount > 0) _amount = amount;
    _currency = resolved['currency'] as String? ?? widget.marketCurrency;
    final validity = resolved['offerValidityMinutes'];
    if (validity is int) _validityMinutes = validity;
    final link = resolved['paymentLink'];
    if (link is Map && link['url'] is String) {
      _pageUrl = link['url'] as String;
      _reuseAttested = true;
    }
    _instructions = resolved['paymentInstructions'] as String? ?? '';
    _message = resolved['offerMessageTemplate'] as String? ?? '';
    _hydrated = true;
  }

  /// Stages the intents after every edit. Fields this page does not manage
  /// keep their intents; fields outside the chosen mode are cleared.
  void _stage() {
    if (!_hydrated || !_snapshot.canEdit) return;
    final current = _snapshot.editorIntents;
    final amount = _amount;
    final pageUrl = _pageUrl.trim();
    final instructions = _instructions.trim();
    final message = _message.trim();
    _controller.stage(
      PrivateEventPreferenceIntents(
        usualDurationMinutes: current.usualDurationMinutes,
        preferredVenueId: current.preferredVenueId,
        admissionPreset: current.admissionPreset,
        offerValidityMinutes: _validityMinutes != null
            ? EventSetupValue.set(_validityMinutes!)
            : const EventSetupValue.clear(),
        offerMessageTemplate: message.isEmpty
            ? const EventSetupValue.clear()
            : EventSetupValue.set(message),
        expectedAmountMinor: switch (_mode) {
          HostOfferSettingsMode.free => const EventSetupValue.set(0),
          null => current.expectedAmountMinor,
          _ =>
            amount != null
                ? EventSetupValue.set(amount)
                : const EventSetupValue.clear(),
        },
        currency: !_isPaid ? current.currency : EventSetupValue.set(_currency),
        collectionPreference: switch (_mode) {
          null => current.collectionPreference,
          HostOfferSettingsMode.free => const EventSetupValue.clear(),
          _ => EventSetupValue.set(_collection!),
        },
        paymentInstructions:
            _mode == HostOfferSettingsMode.manualInstructions &&
                instructions.isNotEmpty
            ? EventSetupValue.set(instructions)
            : const EventSetupValue.clear(),
        paymentLink:
            _mode == HostOfferSettingsMode.reusablePage &&
                _reuseAttested &&
                isCanonicalPublicPaymentPageUrl(pageUrl)
            ? EventSetupValue.set(PaymentLink.on(pageUrl))
            : const EventSetupValue.clear(),
      ),
    );
  }

  /// When an offer made now expires: validity from now, held no later than
  /// the event start. Null while validity is unset or already past.
  int? get _expiryMillis {
    final validity = _validityMinutes;
    final configuration = _snapshot.configuration;
    if (validity == null ||
        validity < 5 ||
        validity > 10080 ||
        configuration == null) {
      return null;
    }
    final expiry = math.min(
      configuration.nowMillis + validity * 60_000,
      configuration.startsAtMillis,
    );
    return expiry > configuration.nowMillis ? expiry : null;
  }

  List<String> _blockers(AppLocalizations l10n) {
    final blockers = <String>[];
    if (_mode == null) blockers.add(l10n.hostOfferPaymentChooseMode);
    if (_mode == HostOfferSettingsMode.catchCheckout &&
        !widget.checkoutAvailable) {
      blockers.add(l10n.hostOfferPaymentCheckoutUnavailable);
    }
    if (_isPaid) {
      final amount = _amount;
      if (amount == null || amount <= 0 || amount > 100000000) {
        blockers.add(l10n.hostOfferPaymentSetAmount);
      }
      if (_mode == HostOfferSettingsMode.reusablePage) {
        final page = _pageUrl.trim();
        if (page.isEmpty) {
          blockers.add(l10n.hostOfferPaymentSetPage);
        } else if (!isCanonicalPublicPaymentPageUrl(page)) {
          blockers.add(l10n.hostsEventDefaultsInvalidReusablePage);
        } else if (!_reuseAttested) {
          blockers.add(l10n.hostOfferPaymentConfirmReuse);
        }
      }
      if (_mode == HostOfferSettingsMode.manualInstructions &&
          _instructions.trim().isEmpty) {
        blockers.add(l10n.hostOfferPaymentSetInstructions);
      }
    }
    final validity = _validityMinutes;
    if (validity == null || validity < 5 || validity > 10080) {
      blockers.add(l10n.hostOfferPaymentSetValidity);
    }
    return blockers;
  }

  String _summary(AppLocalizations l10n) {
    if (_mode == HostOfferSettingsMode.free) {
      return l10n.hostOfferPaymentReadyFree;
    }
    final amount = _amount;
    return l10n.hostOfferPaymentReadyPaid(
      amount: amount == null ? '' : hostOfferAmountText(amount, _currency),
      collection: _mode == null
          ? ''
          : hostOfferSettingsModeTitle(l10n, _mode!).toLowerCase(),
    );
  }

  Future<void> _save() async {
    if (!_snapshot.canEdit) return;
    // Without a review endpoint the command journal still guards the write.
    if (!_snapshot.previewAvailable) {
      await _controller.save(_snapshot.editorIntents);
      if (mounted && _snapshot.error == null && !_snapshot.hasPending) {
        widget.onBack();
      }
      return;
    }
    await _controller.previewChanges();
    if (!mounted || _snapshot.review == null) return;
    final summary = _summary(context.l10n);
    final confirmed = await showCatchBottomSheet<bool>(
      context: context,
      builder: (context) => HostOfferSettingsReviewSheet(
        review: _snapshot.review!,
        summary: summary,
        marketCurrency: widget.marketCurrency,
      ),
    );
    if (confirmed != true || !mounted) return;
    await _controller.applyReview();
    if (mounted && _snapshot.error == null && !_snapshot.hasPending) {
      widget.onBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final snapshot = ref.watch(
      eventOfferPreferencesControllerProvider(widget.scope),
    );
    if (!_hydrated && snapshot.hasLoadedEvent && snapshot.defaults != null) {
      _hydrate();
    }
    final loading = snapshot.loading && !snapshot.hasLoadedEvent;
    // Nothing here can be changed before the event's settings are read.
    final unread = !loading && !snapshot.hasLoadedEvent && !snapshot.hasPending
        ? snapshot.error
        : null;
    final blockers = _blockers(l10n);
    final editable = snapshot.canEdit;
    final saving = snapshot.saving || snapshot.previewing;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-offer-settings-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOfferPaymentTitle,
          kicker:
              widget.eventName ??
              snapshot.eventName ??
              l10n.hostsPrivateEventPayments,
          back: CatchTopBarBack(
            label: l10n.hostFormsBack,
            onPressed: widget.onBack,
          ),
        ),
        body: loading || unread != null
            ? HostOfferSettingsUnreadBody(
                data: unread == null
                    ? const CatchData.loading()
                    : catchDataFailed(
                        context,
                        unread,
                        failed: l10n.hostsEventPreferenceError,
                        errorContext: AppErrorContext.event,
                        onRetry: () => unawaited(_controller.load()),
                      ),
              )
            : CatchPageBody.sections(lane: CatchPageBodySize.reading, [
                if (snapshot.hasPending)
                  CatchNotice.inline(
                    key: const ValueKey('offer-payment-pending'),
                    title: l10n.hostsEventPreferencePending,
                    body: l10n.hostsEventPreferencePendingBody,
                    icon: CatchIcons.time,
                    actions: [
                      CatchNoticeAction(
                        label: l10n.hostsEventPreferenceRetry,
                        onPressed: () => unawaited(_controller.retryPending()),
                      ),
                    ],
                  ),
                HostOfferSettingsModeSection(
                  mode: _mode,
                  expanded: _choosing,
                  editable: editable,
                  checkoutAvailable: widget.checkoutAvailable,
                  onSelected: (mode) {
                    setState(() {
                      _mode = mode;
                      _choosing = false;
                    });
                    _stage();
                  },
                  onChange: () => setState(() => _choosing = true),
                ),
                if (_mode case final mode?) ...[
                  HostOfferSettingsDetailsSection(
                    mode: mode,
                    editable: editable,
                    amount: _amount,
                    currency: _currency,
                    onAmount: (amount) {
                      setState(() => _amount = amount);
                      _stage();
                    },
                    onCurrency: (currency) {
                      // The number stays; what it counts changes.
                      final amount = _amount;
                      setState(() {
                        _amount = amount == null
                            ? null
                            : (currencyMajorUnits(amount, _currency) *
                                      currencyDefinitionForCode(
                                        currency,
                                      ).minorUnitFactor)
                                  .round();
                        _currency = currency;
                      });
                      _stage();
                    },
                    pageUrl: _pageUrl,
                    instructions: _instructions,
                    message: _message,
                    validityMinutes: _validityMinutes,
                    expiryMillis: _expiryMillis,
                    onPageUrl: (url) {
                      setState(() => _pageUrl = url);
                      _stage();
                    },
                    onValidity: (minutes) {
                      setState(() => _validityMinutes = minutes);
                      _stage();
                    },
                    onInstructions: (text) {
                      setState(() => _instructions = text);
                      _stage();
                    },
                    onMessage: (text) {
                      setState(() => _message = text);
                      _stage();
                    },
                  ),
                  if (mode == HostOfferSettingsMode.reusablePage)
                    CatchSection(
                      children: [
                        CatchSettingRow(
                          key: const ValueKey('offer-payment-page-reuse'),
                          title: l10n.hostOfferPaymentPageReuse,
                          support: l10n.hostOfferPaymentPageReuseBody,
                          contractExemption:
                              'Host confirmation before an own link is set; not sent.',
                          value: _reuseAttested,
                          onChanged: !editable
                              ? null
                              : (value) {
                                  setState(() => _reuseAttested = value);
                                  _stage();
                                },
                        ),
                      ],
                    ),
                  if (mode == HostOfferSettingsMode.personalRequest)
                    CatchNotice.inline(
                      title: l10n.hostsEventDefaultsPersonalRequest,
                      body: l10n.hostOfferPaymentRequestLinksBody,
                      icon: CatchIcons.link,
                    ),
                  HostOfferSettingsConfirmationNotice(mode: mode),
                  CatchText(
                    l10n.hostsEventPreferenceProviderHint,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                ],
                CatchText(
                  l10n.hostsEventPreferencePublishedHint,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              ]),
        dock: unread != null
            ? null
            : CatchDock(
                header: snapshot.error != null
                    ? CatchLocalizedErrorBanner(
                        snapshot.error!,
                        context: AppErrorContext.event,
                      )
                    : CatchText(
                        blockers.isEmpty ? _summary(l10n) : blockers.first,
                        key: const ValueKey('offer-payment-dock-line'),
                        variant: CatchTextVariant.bodySmall,
                        tone: blockers.isEmpty
                            ? CatchTextTone.inherit
                            : CatchTextTone.secondary,
                        maxLines: 2,
                      ),
                primary: CatchDockAction(
                  label: l10n.hostOfferPaymentSave,
                  loading: saving,
                  onPressed: editable && blockers.isEmpty && !loading
                      ? () => unawaited(_save())
                      : null,
                ),
              ),
      ),
    );
  }
}
