import 'package:catch_forms/data/event_offer_preferences_repository.dart';
import 'package:catch_host_app/events/offer_validity_text.dart';
import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/currency_field.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How guests pay: every mode while the host chooses, then the chosen
/// mode alone with Change. Catch checkout stays visible but cannot be
/// chosen until it is available.
class HostOfferSettingsModeSection extends StatelessWidget {
  const HostOfferSettingsModeSection({
    super.key,
    required this.mode,
    required this.expanded,
    required this.editable,
    required this.checkoutAvailable,
    required this.onSelected,
    required this.onChange,
  });

  final HostOfferSettingsMode? mode;

  /// The host is choosing again.
  final bool expanded;
  final bool editable;
  final bool checkoutAvailable;
  final ValueChanged<HostOfferSettingsMode> onSelected;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final chosen = mode;
    final choosing = chosen == null || expanded;
    return CatchSection(
      title: l10n.hostOfferPaymentModeHeading,
      dividers: CatchSectionPlacement.spaced,
      action: choosing || !editable
          ? null
          : CatchSectionAction(
              label: l10n.hostOfferPaymentModeChange,
              onPressed: onChange,
            ),
      children: [
        for (final candidate
            in choosing ? HostOfferSettingsMode.values : [chosen])
          Semantics(
            selected: chosen == candidate,
            inMutuallyExclusiveGroup: true,
            child: CatchChoiceTile(
              key: ValueKey('offer-payment-mode-${candidate.name}'),
              variant: CatchChoiceTileVariant.row,
              title:
                  candidate == HostOfferSettingsMode.catchCheckout &&
                      !checkoutAvailable
                  ? '${hostOfferSettingsModeTitle(l10n, candidate)} · '
                        '${l10n.hostOfferPaymentComingSoon}'
                  : hostOfferSettingsModeTitle(l10n, candidate),
              subtitle: hostOfferSettingsModeBody(l10n, candidate),
              selected: chosen == candidate,
              contractExemption: 'Offer collection mode, staged locally.',
              onTap: !editable
                  ? null
                  : !choosing
                  ? onChange
                  : candidate == HostOfferSettingsMode.catchCheckout &&
                        !checkoutAvailable
                  ? null
                  : () => onSelected(candidate),
            ),
          ),
      ],
    );
  }
}

/// The fields the chosen mode needs: amount and currency for a paid mode,
/// how long an offer is held, the page link and its reuse confirmation,
/// the payment instructions and the offer message. The page owns every
/// value; this section only draws them.
class HostOfferSettingsDetailsSection extends StatelessWidget {
  const HostOfferSettingsDetailsSection({
    super.key,
    required this.mode,
    required this.editable,
    required this.amount,
    required this.currency,
    required this.onAmount,
    required this.onCurrency,
    required this.pageUrl,
    required this.instructions,
    required this.message,
    required this.validityMinutes,
    required this.reuseAttested,
    required this.expiryMillis,
    required this.onPageUrl,
    required this.onValidity,
    required this.onReuseAttested,
    required this.onInstructions,
    required this.onMessage,
  });

  final HostOfferSettingsMode mode;
  final bool editable;

  /// The price in [currency]'s smallest coin; null until there is one.
  final int? amount;
  final String currency;
  final ValueChanged<int?> onAmount;
  final ValueChanged<String> onCurrency;

  /// What is typed so far, as it was typed.
  final String pageUrl;
  final String instructions;
  final String message;
  final int? validityMinutes;
  final bool reuseAttested;

  /// When an offer made now would expire; null while unset or past.
  final int? expiryMillis;
  final ValueChanged<String> onPageUrl;
  final ValueChanged<int?> onValidity;
  final ValueChanged<bool> onReuseAttested;
  final ValueChanged<String> onInstructions;
  final ValueChanged<String> onMessage;

  /// From five minutes to the seven days the server takes at most.
  static const _lengths = [
    ...[5, 15, 30, 60, 120, 180, 360, 720],
    ...[1440, 2880, 4320, 7200, 10080],
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fields = CatchFormScope(
      limits: _offerLimits,
      child: CatchSection(
        title: l10n.hostOfferPaymentDetailsHeading,
        children: [
          if (mode != HostOfferSettingsMode.free) ...[
            CatchMoneyField(
              key: const ValueKey('offer-payment-amount'),
              field: _OfferField.amount,
              label: l10n.hostOfferPaymentAmount,
              currency: fieldCurrency(currency),
              amount: amount,
              onChanged: editable ? onAmount : null,
              help: l10n.hostOfferPaymentAmountHint,
            ),
            CurrencyField(
              key: const ValueKey('offer-payment-currency'),
              label: l10n.hostsEventDefaultsCurrency,
              value: currency,
              onChanged: editable ? onCurrency : null,
            ),
          ],
          CatchDurationField(
            key: const ValueKey('offer-payment-validity'),
            label: l10n.hostOfferPaymentValidity,
            help: [
              l10n.hostOfferPaymentValidityHint,
              if (expiryMillis case final millis?)
                '${l10n.hostOfferPaymentExpires}: ${AppTimeFormatters.dateTime(DateTime.fromMillisecondsSinceEpoch(millis))}',
            ].join('\n'),
            minutes: validityMinutes,
            steps: _lengths,
            onChanged: editable ? onValidity : null,
          ),
          if (mode == HostOfferSettingsMode.reusablePage)
            CatchTextField(
              key: const ValueKey('offer-payment-page-url'),
              field: _OfferField.pageUrl,
              label: l10n.hostOfferPaymentPageLink,
              help: l10n.hostOfferPaymentPageLinkHint,
              example: l10n.hostsEventDefaultsReusablePageHint,
              mode: CatchTextFieldMode.web,
              value: pageUrl,
              onChanged: editable ? onPageUrl : null,
            ),
          if (mode == HostOfferSettingsMode.manualInstructions)
            CatchTextField.paragraph(
              key: const ValueKey('offer-payment-instructions'),
              field: _OfferField.instructions,
              label: l10n.hostsEventDefaultsPaymentInstructions,
              help: l10n.hostOfferPaymentInstructionsHelper,
              example: l10n.hostOfferPaymentInstructionsHint,
              value: instructions,
              onChanged: editable ? onInstructions : null,
            ),
          CatchTextField.paragraph(
            key: const ValueKey('offer-payment-message'),
            field: _OfferField.message,
            label: l10n.hostOfferPaymentMessage,
            help: l10n.hostOfferPaymentMessageHint,
            optional: true,
            value: message,
            onChanged: editable ? onMessage : null,
          ),
        ],
      ),
    );
    if (mode != HostOfferSettingsMode.reusablePage) return fields;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        fields,
        CatchSettingRow(
          key: const ValueKey('offer-payment-page-reuse'),
          title: l10n.hostOfferPaymentPageReuse,
          support: l10n.hostOfferPaymentPageReuseBody,
          contractExemption:
              'Host confirmation before an own link is set; not sent.',
          value: reuseAttested,
          onChanged: editable ? onReuseAttested : null,
        ),
      ],
    );
  }
}

enum _OfferField { amount, pageUrl, instructions, message }

final _offerLimits = {
  _OfferField.amount: CatchContractConstraints
      .configureEventOfferPreferencesCallablePayloadIntentsExpectedAmountMinorValue
      .limits,
  _OfferField.pageUrl: CatchContractConstraints
      .configureEventOfferPreferencesCallablePayloadIntentsPaymentLinkValueUrl
      .limits
      .needed,
  _OfferField.instructions: CatchContractConstraints
      .configureEventOfferPreferencesCallablePayloadIntentsPaymentInstructionsValue
      .limits
      .needed,
  // No contract: an empty message clears the saved one instead of being sent.
  _OfferField.message: const CatchFieldLimits(maxLength: 1000),
};

/// How an offer in the chosen mode is confirmed, said plainly before the
/// host saves.
class HostOfferSettingsConfirmationNotice extends StatelessWidget {
  const HostOfferSettingsConfirmationNotice({super.key, required this.mode});

  final HostOfferSettingsMode mode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (title, body, icon, tone) = switch (mode) {
      HostOfferSettingsMode.free => (
        l10n.hostOfferPaymentConfirmFreeTitle,
        l10n.hostOfferPaymentConfirmFreeBody,
        CatchIcons.taskDone,
        CatchNoticeTone.success,
      ),
      HostOfferSettingsMode.catchCheckout => (
        l10n.hostOfferPaymentConfirmAutoTitle,
        l10n.hostOfferPaymentConfirmAutoBody,
        CatchIcons.verified,
        CatchNoticeTone.success,
      ),
      HostOfferSettingsMode.reusablePage => (
        l10n.hostOfferPaymentConfirmManualTitle,
        l10n.hostOfferPaymentConfirmPageBody,
        CatchIcons.taskDone,
        CatchNoticeTone.warning,
      ),
      HostOfferSettingsMode.personalRequest => (
        l10n.hostOfferPaymentConfirmManualTitle,
        l10n.hostOfferPaymentConfirmRequestBody,
        CatchIcons.taskDone,
        CatchNoticeTone.warning,
      ),
      HostOfferSettingsMode.manualInstructions => (
        l10n.hostOfferPaymentConfirmManualTitle,
        l10n.hostOfferPaymentConfirmManualBody,
        CatchIcons.taskDone,
        CatchNoticeTone.warning,
      ),
    };
    return CatchSection(
      title: l10n.hostOfferPaymentConfirmationHeading,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchNotice.inline(
          key: const ValueKey('offer-payment-confirmation'),
          title: title,
          body: body,
          icon: icon,
          tone: tone,
        ),
      ],
    );
  }
}

/// The server's review of the staged terms: each changed field, before and
/// after. Cancel keeps the draft; Apply returns true.
class HostOfferSettingsReviewSheet extends StatelessWidget {
  const HostOfferSettingsReviewSheet({
    super.key,
    required this.review,
    required this.summary,
    this.marketCurrency = defaultCurrencyCode,
  });

  final EventOfferPreferencesPreview review;
  final String summary;

  /// The currency an amount is read in when the review names none.
  final String marketCurrency;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final current = review.current?.resolvedValues;
    final candidate = review.candidate.resolvedValues;
    final changed = [
      for (final key in hostOfferManagedFields)
        if (current == null
            ? candidate[key] != null
            : !_same(current[key], candidate[key]))
          key,
    ];
    return CatchSheet.sections(
      [
        CatchNotice.inline(
          title: l10n.hostOfferPaymentReviewBody,
          body: _existingOffersText(l10n),
          icon: CatchIcons.info,
        ),
        CatchSection(
          children: [
            if (changed.isEmpty)
              CatchFactRow(
                label: l10n.hostsEventPreferenceNoChanges,
                value: null,
              )
            else
              for (final key in changed)
                CatchFactRow(
                  label: _fieldTitle(l10n, key),
                  value: l10n.hostsEventPreferenceBeforeAfter(
                    before: _preview(l10n, key, current?[key]),
                    after: _preview(l10n, key, candidate[key]),
                  ),
                ),
          ],
        ),
      ],
      title: l10n.hostOfferPaymentReviewTitle,
      subtitle: summary,
      primary: CatchDockAction(
        key: const ValueKey('offer-payment-review-apply'),
        label: l10n.hostsEventPreferenceApply,
        onPressed: () => Navigator.of(context).pop(true),
      ),
      secondary: CatchDockAction(
        label: l10n.coreCatchFieldLabelCancel,
        onPressed: () => Navigator.of(context).pop(false),
      ),
    );
  }

  /// Who the change leaves as they are, and which drafts it makes stale.
  String _existingOffersText(AppLocalizations l10n) {
    final existing = review.existingOffers;
    if (existing == null) return l10n.hostsEventPreferencePublishedHint;
    final EventOffersAlreadyMade(:offered, :drafts) = existing;
    return [
      if (offered > 0 || drafts == 0)
        l10n.hostOfferPaymentReviewOffered(count: offered),
      if (drafts > 0) l10n.hostOfferPaymentReviewDrafts(count: drafts),
    ].join(' ');
  }

  static bool _same(Object? a, Object? b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.entries.every((entry) => b[entry.key] == entry.value);
    }
    return a == b;
  }

  static String _fieldTitle(AppLocalizations l10n, String key) => switch (key) {
    'offerValidityMinutes' => l10n.hostOfferPaymentValidity,
    'collectionPreference' => l10n.hostsEventDefaultsCollectionPreference,
    'currency' => l10n.hostsEventDefaultsCurrency,
    'offerMessageTemplate' => l10n.hostOfferPaymentMessage,
    'paymentInstructions' => l10n.hostsEventDefaultsPaymentInstructions,
    'paymentLink' => l10n.hostOfferPaymentPageLink,
    _ => l10n.hostsEventPreferenceExpectedAmount,
  };

  String _preview(AppLocalizations l10n, String key, Object? value) {
    if (value == null) return l10n.hostsEventPreferenceNotSet;
    if (key == 'expectedAmountMinor' && value is int) {
      final currency = review.candidate.resolvedValues['currency'];
      return hostOfferAmountText(
        value,
        currency is String ? currency : marketCurrency,
      );
    }
    if (key == 'collectionPreference' && value is String) {
      final mode = hostOfferSettingsModeFor(value);
      return mode == null
          ? l10n.hostsEventPreferenceNotSet
          : hostOfferSettingsModeTitle(l10n, mode);
    }
    if (key == 'offerValidityMinutes' && value is int) {
      return hostOfferValidityText(l10n, value);
    }
    if (value is Map) return value['url']?.toString() ?? '';
    return value.toString();
  }
}
