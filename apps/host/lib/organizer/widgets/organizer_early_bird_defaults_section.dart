import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_host_app/create/validators.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The early-bird pricing new paid events start with: its switch and, while it
/// is on, its three amounts and what they come to in one line. One row group
/// for the policy defaults section.
///
/// Demand pricing moves the price already, so while that is on ([blocked]) the
/// switch is off and says why.
class OrganizerEarlyBirdDefaultsSection extends StatefulWidget {
  const OrganizerEarlyBirdDefaultsSection({
    super.key,
    required this.fillPricing,
    required this.currencyCode,
    required this.blocked,
    required this.onChanged,
  });

  final EventFillPricing? fillPricing;
  final String currencyCode;
  final bool blocked;
  final ValueChanged<EventFillPricing?> onChanged;

  @override
  State<OrganizerEarlyBirdDefaultsSection> createState() =>
      _OrganizerEarlyBirdDefaultsSectionState();
}

/// The three amounts, each edited on its own.
enum _Amount { step, places, max }

/// Where the amounts start when the switch goes on; the host changes them.
const _toStart = EventFillPricing(
  step: MoneyAmount.inPaise(10000),
  maxIncrease: MoneyAmount.inPaise(30000),
  placesPerStep: 10,
);

class _OrganizerEarlyBirdDefaultsSectionState
    extends State<OrganizerEarlyBirdDefaultsSection> {
  late final Map<_Amount, TextEditingController> _text = {
    for (final amount in _Amount.values)
      amount: TextEditingController(text: _saved(amount)),
  };
  _Amount? _open;
  String? _error;

  @override
  void didUpdateWidget(covariant OrganizerEarlyBirdDefaultsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fillPricing == widget.fillPricing &&
        oldWidget.currencyCode == widget.currencyCode) {
      return;
    }
    for (final amount in _Amount.values) {
      _show(amount);
    }
  }

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _saved(_Amount amount) {
    final fill = widget.fillPricing;
    return switch (amount) {
      _Amount.places => fill?.placesPerStep.toString() ?? '',
      _Amount.step => _major(fill?.step),
      _Amount.max => _major(fill?.maxIncrease),
    };
  }

  String _major(MoneyAmount? value) => minorCurrencyAmountInputText(
    value?.inPaise,
    currencyCode: widget.currencyCode,
  );

  String _money(MoneyAmount value) => EventFormatters.priceInPaise(
    value.inPaise,
    currencyCode: widget.currencyCode,
  );

  void _show(_Amount amount) {
    final saved = _saved(amount);
    final controller = _text[amount]!;
    if (controller.text != saved) controller.text = saved;
  }

  void _setOpen(_Amount? amount) => setState(() {
    _open = amount;
    _error = null;
  });

  void _submit(_Amount amount, EventFillPricing fill) {
    final l10n = context.l10n;
    final text = _text[amount]!.text;
    var error = positiveRequiredValidator(text, l10n);
    if (error == null) {
      final minor = MoneyAmount.inPaise(
        parseMajorCurrencyAmountToMinorUnits(
          text,
          currencyCode: widget.currencyCode,
        )!,
      );
      final next = switch (amount) {
        _Amount.step => fill.copyWith(step: minor),
        _Amount.max => fill.copyWith(maxIncrease: minor),
        _Amount.places => fill.copyWith(placesPerStep: int.parse(text.trim())),
      };
      if (next.maxIncrease.inPaise >= next.step.inPaise) {
        widget.onChanged(next);
        _setOpen(null);
        return;
      }
      error = amount == _Amount.max
          ? l10n.hostEarlyBirdMaxTooLow(step: _money(next.step))
          : l10n.hostEarlyBirdStepTooHigh(max: _money(next.maxIncrease));
    }
    setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final fill = widget.blocked ? null : widget.fillPricing;
    return CatchFieldLanes.divided(
      children: [
        CatchField.toggle(
          key: const ValueKey<String>('event-policy-early-bird'),
          copy: copy,
          title: l10n.hostEarlyBirdTitle,
          contract:
              CatchContractConstraints.mobileFormStateEventFillPricingEnabled,
          body: widget.blocked
              ? l10n.hostEarlyBirdBlocked
              : l10n.hostEarlyBirdDefaultBody,
          value: fill != null,
          onChanged: widget.blocked
              ? null
              : (on) => widget.onChanged(on ? _toStart : null),
        ),
        if (fill != null) ...[
          for (final (amount, title, contract, icon) in [
            (
              _Amount.step,
              l10n.hostEarlyBirdStep,
              CatchContractConstraints
                  .createOrganizerCallablePayloadHostDefaultsEventPolicyFillPricingStepInPaise,
              CatchIcons.trend,
            ),
            (
              _Amount.places,
              l10n.hostEarlyBirdPlaces,
              CatchContractConstraints
                  .createOrganizerCallablePayloadHostDefaultsEventPolicyFillPricingPlacesPerStep,
              CatchIcons.people,
            ),
            (
              _Amount.max,
              l10n.hostEarlyBirdMax,
              CatchContractConstraints
                  .createOrganizerCallablePayloadHostDefaultsEventPolicyFillPricingMaxIncreaseInPaise,
              CatchIcons.pricing,
            ),
          ])
            CatchField.inputActions(
              key: ValueKey<String>('event-policy-early-bird-${amount.name}'),
              copy: copy,
              title: title,
              contract: contract,
              controller: _text[amount]!,
              open: _open == amount,
              onOpenChanged: (open) => _setOpen(open ? amount : null),
              onCancel: () {
                _show(amount);
                _setOpen(null);
              },
              onSubmit: () => _submit(amount, fill),
              icon: icon,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              error: _open == amount ? _error : null,
              onChanged: (_) => setState(() => _error = null),
            ),
          Padding(
            key: const ValueKey<String>('event-policy-early-bird-example'),
            padding: const EdgeInsets.only(
              top: CatchFieldTokens.rowVerticalPadding,
            ),
            child: CatchText(
              l10n.hostEarlyBirdDefaultExample(
                places: fill.placesPerStep,
                step: _money(fill.step),
                max: _money(fill.maxIncrease),
              ),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ),
        ],
      ],
    );
  }
}
