import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The price new events start with, saved once its box is left.
class HostEventDefaultPriceField extends StatefulWidget
    with CatchOutlinedField {
  const HostEventDefaultPriceField({
    super.key,
    required this.amount,
    required this.currency,
    required this.onSave,
    this.help,
  });

  /// In [currency]'s smallest coin; null while no price is set.
  final int? amount;
  final String currency;

  /// Null locks the field.
  final ValueChanged<int?>? onSave;
  final String? help;

  @override
  State<HostEventDefaultPriceField> createState() =>
      _HostEventDefaultPriceFieldState();
}

/// The same limits an event's own price has; new events may also have none.
final _limits = {
  CreateField.price: createFieldLimits[CreateField.price]!.whenGiven,
};

class _HostEventDefaultPriceFieldState
    extends State<HostEventDefaultPriceField> {
  late int? _amount = widget.amount;

  @override
  void didUpdateWidget(HostEventDefaultPriceField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.amount != widget.amount) _amount = widget.amount;
  }

  bool get _tooHigh => (_amount ?? 0) > createHighestPriceMinor;

  void _onFocus(bool focused) {
    if (focused || _tooHigh || _amount == widget.amount) return;
    widget.onSave?.call(_amount);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onFocus,
      child: CatchFormScope(
        limits: _limits,
        child: CatchMoneyField(
          field: CreateField.price,
          label: l10n.hostEventSettingsStartingPrice,
          currency: fieldCurrency(widget.currency),
          amount: _amount,
          onChanged: widget.onSave == null
              ? null
              : (amount) => setState(() => _amount = amount),
          help: widget.help,
          error: _tooHigh
              ? l10n.hostCreatePriceTooHigh(
                  price: EventFormatters.priceInPaise(
                    createHighestPriceMinor,
                    currencyCode: widget.currency,
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
