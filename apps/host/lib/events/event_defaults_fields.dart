import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Saves the defaults with one of them changed.
typedef ChangeEventDefaults = ValueChanged<ManagerEventSetupPreferences>;

/// What the form calls the event defaults an event itself has no field for.
enum HostEventDefaultField { places, offerMessage }

final _limits = <Object, CatchFieldLimits>{
  // The same limits an event's own price has; new events may also have none.
  CreateField.price: createFieldLimits[CreateField.price]!.whenGiven,
  HostEventDefaultField.places: CatchContractConstraints
      .updateOrganizerEventSetupDefaultsCallablePayloadChangesPlacesValue
      .limits
      .whenGiven,
  HostEventDefaultField.offerMessage: CatchContractConstraints
      .updateOrganizerEventSetupDefaultsCallablePayloadChangesOfferMessageTemplateValue
      .limits
      .whenGiven,
};

/// One default that is typed. It saves once the field is left, and a [stepped]
/// change at once. Until then the field keeps what was typed.
class HostEventDefaultDraft<T> extends StatefulWidget with CatchOutlinedField {
  const HostEventDefaultDraft({
    super.key,
    required this.value,
    required this.onSave,
    required this.builder,
    this.canSave,
    this.stepped,
  });

  final T value;

  /// Null locks the field.
  final ValueChanged<T>? onSave;

  /// False keeps what is typed in the field.
  final bool Function(T value)? canSave;

  /// Whether a change from one value to another is a step, not typing.
  final bool Function(T from, T to)? stepped;
  final Widget Function(
    BuildContext context,
    T value,
    ValueChanged<T>? onChanged,
  )
  builder;

  @override
  State<HostEventDefaultDraft<T>> createState() =>
      _HostEventDefaultDraftState<T>();
}

class _HostEventDefaultDraftState<T> extends State<HostEventDefaultDraft<T>> {
  late T _value = widget.value;

  /// Typed here and not saved yet, so a newer saved value does not replace it.
  bool _edited = false;
  bool _focused = false;

  @override
  void didUpdateWidget(HostEventDefaultDraft<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_edited) _value = widget.value;
    // What was typed when the field was locked goes once it opens again.
    if (_edited && !_focused && oldWidget.onSave == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _save();
      });
    }
  }

  void _change(T value) {
    final steps = widget.stepped?.call(_value, value) ?? false;
    setState(() {
      _value = value;
      _edited = true;
    });
    if (steps) _save();
  }

  void _save() {
    final onSave = widget.onSave;
    if (!_edited || onSave == null) return;
    if (!(widget.canSave?.call(_value) ?? true)) return;
    _edited = false;
    onSave(_value);
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (focused) {
      _focused = focused;
      if (!focused) _save();
    },
    child: CatchFormScope(
      limits: _limits,
      child: widget.builder(
        context,
        _value,
        widget.onSave == null ? null : _change,
      ),
    ),
  );
}

/// The price new events start with, in [currency].
class HostEventDefaultPriceField extends StatelessWidget
    with CatchOutlinedField {
  const HostEventDefaultPriceField({
    super.key,
    required this.preferences,
    required this.currency,
    required this.onChange,
    this.help,
  });

  final ManagerEventSetupPreferences preferences;
  final String currency;

  /// Null locks the field.
  final ChangeEventDefaults? onChange;
  final String? help;

  static bool _allowed(int? amount) => (amount ?? 0) <= createHighestPriceMinor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onChange = this.onChange;
    return HostEventDefaultDraft<int?>(
      value: preferences.startingPriceMinor,
      canSave: _allowed,
      onSave: onChange == null
          ? null
          : (amount) =>
                onChange(preferences.copyWith(startingPriceMinor: amount)),
      builder: (context, amount, onChanged) => CatchMoneyField(
        field: CreateField.price,
        label: l10n.hostEventSettingsStartingPrice,
        currency: fieldCurrency(currency),
        amount: amount,
        onChanged: onChanged,
        help: help,
        error: _allowed(amount)
            ? null
            : l10n.hostCreatePriceTooHigh(
                price: EventFormatters.priceInPaise(
                  createHighestPriceMinor,
                  currencyCode: currency,
                ),
              ),
      ),
    );
  }
}

/// How many places new events start with.
class HostEventDefaultPlacesField extends StatelessWidget
    with CatchOutlinedField {
  const HostEventDefaultPlacesField({
    super.key,
    required this.preferences,
    required this.onChange,
  });

  final ManagerEventSetupPreferences preferences;

  /// Null locks the field.
  final ChangeEventDefaults? onChange;

  @override
  Widget build(BuildContext context) {
    final onChange = this.onChange;
    return HostEventDefaultDraft<int>(
      value: preferences.places ?? 30,
      onSave: onChange == null
          ? null
          : (places) => onChange(preferences.copyWith(places: places)),
      // A chip moves it by one, and typing seldom does.
      stepped: (from, to) => (from - to).abs() == 1,
      builder: (context, places, onChanged) => CatchStepperField(
        field: HostEventDefaultField.places,
        title: context.l10n.hostEventSettingsPlaces,
        value: places,
        onChanged: onChanged,
      ),
    );
  }
}

/// The words a new event's offers start with.
class HostEventDefaultMessageField extends StatelessWidget
    with CatchOutlinedField {
  const HostEventDefaultMessageField({
    super.key,
    required this.preferences,
    required this.onChange,
  });

  final ManagerEventSetupPreferences preferences;

  /// Null locks the field.
  final ChangeEventDefaults? onChange;

  static bool _allowed(String text) => text.trim().length <= 1000;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onChange = this.onChange;
    return HostEventDefaultDraft<String>(
      value: preferences.offerMessageTemplate ?? '',
      canSave: _allowed,
      onSave: onChange == null
          ? null
          : (text) {
              final message = text.trim();
              onChange(
                preferences.copyWith(
                  offerMessageTemplate: message.isEmpty ? null : message,
                ),
              );
            },
      builder: (context, text, onChanged) => CatchTextField.paragraph(
        field: HostEventDefaultField.offerMessage,
        label: l10n.hostsEventDefaultsMessageTemplate,
        optional: true,
        example: l10n.hostsEventDefaultsMessageTemplateHint,
        value: text,
        onChanged: onChanged,
        error: _allowed(text) ? null : l10n.hostsEventDefaultsTextTooLong,
      ),
    );
  }
}
