import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/phone/phone_dial_codes.dart';
import 'package:catch_platform/phone/whole_phone_number.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A phone number the app keeps as one text, such as +919000000015, with its
/// country picker. It reports the whole number, or nothing while it is empty,
/// and says when a number left behind is not a whole one
/// ([emptyOrWholePhone]). A [phone] kept without its country code shows after
/// [dialCode] and stays as it is until it is changed.
class WholePhoneField extends StatefulWidget with CatchOutlinedField {
  const WholePhoneField({
    super.key,
    required this.label,
    required this.onChanged,
    this.phone = '',
    this.dialCode,
    this.help,
    this.optional = false,
    this.mayStay = false,
    this.onDone,
  });

  final String label;
  final String phone;

  /// Null locks the field.
  final ValueChanged<String>? onChanged;

  /// Where an empty field starts; India's without one.
  final String? dialCode;
  final String? help;
  final bool optional;

  /// The page takes the number it opened with as it is, whole or not, so only a
  /// changed one is judged.
  final bool mayStay;
  final VoidCallback? onDone;

  @override
  State<WholePhoneField> createState() => _WholePhoneFieldState();
}

class _WholePhoneFieldState extends State<WholePhoneField> {
  late PhoneParts _parts = _split();
  late final String _raw;
  late final String _opened;
  bool _left = false;

  PhoneParts _split() {
    final phone = widget.phone.replaceAll(RegExp(r'[\s().-]'), '');
    return splitPhoneNumber(phone) ??
        (
          dialCode: widget.dialCode ?? defaultCountryMarket.dialCode,
          number: phone,
        );
  }

  String get _phone =>
      wholePhoneNumber(dialCode: _parts.dialCode, typed: _parts.number);

  @override
  void initState() {
    super.initState();
    _raw = widget.phone;
    _opened = _phone;
  }

  @override
  void didUpdateWidget(WholePhoneField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.phone != oldWidget.phone && widget.phone != _phone) {
      _parts = _split();
      // Nobody is typing it, so half a number says so at once.
      _left = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final onChanged = widget.onChanged;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => setState(() => _left = !focused),
      child: PhoneNumberField(
        // No contract: emptyOrWholePhone checks the whole number.
        label: widget.label,
        value: _parts,
        onChanged: onChanged == null
            ? null
            : (parts) {
                setState(() => _parts = parts);
                // Typed back, it is the number it was.
                onChanged(_phone == _opened ? _raw : _phone);
              },
        help: widget.help,
        optional: widget.optional,
        error:
            _left &&
                !emptyOrWholePhone(_phone) &&
                !(widget.mayStay && _phone == _opened)
            ? context.l10n.phoneNumberNotWhole
            : null,
        onDone: widget.onDone,
      ),
    );
  }
}
