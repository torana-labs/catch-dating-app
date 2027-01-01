import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/phone/phone_dial_codes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A phone number with its country picker, India first, under a title. It
/// reports the whole number, or nothing while it is empty, and says when a
/// number left behind is not a whole one ([programPhoneReady]). It opens on
/// [initialPhone] and reports nothing until that is changed.
class ProgramPhoneField extends StatefulWidget with CatchOutlinedField {
  const ProgramPhoneField({
    super.key,
    required this.title,
    required this.onChanged,
    this.initialPhone,
    this.inputKey,
  });

  final String title;
  final ValueChanged<String> onChanged;
  final String? initialPhone;
  final Key? inputKey;

  @override
  State<ProgramPhoneField> createState() => _ProgramPhoneFieldState();
}

class _ProgramPhoneFieldState extends State<ProgramPhoneField> {
  late final _saved = splitPhoneNumber(widget.initialPhone ?? '');
  late String _number = _saved?.number ?? widget.initialPhone ?? '';
  late String _dialCode = _saved?.dialCode ?? defaultCountryMarket.dialCode;
  bool _left = false;

  String get _phone => programPhoneNumber(dialCode: _dialCode, typed: _number);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wrong = _left && !programPhoneReady(_phone);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => setState(() => _left = !focused),
      child: PhoneNumberField(
        // No contract: programPhoneReady checks the whole number.
        key: widget.inputKey,
        label: widget.title,
        value: (dialCode: _dialCode, number: _number),
        onChanged: (phone) {
          setState(() {
            _dialCode = phone.dialCode;
            _number = phone.number;
          });
          widget.onChanged(_phone);
        },
        error: wrong ? l10n.authInvalidPhoneNumber : null,
      ),
    );
  }
}
