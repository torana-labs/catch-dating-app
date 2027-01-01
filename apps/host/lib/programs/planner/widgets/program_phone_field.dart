import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/sign_in/auth_step_screen.dart';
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
  late final _number = TextEditingController(
    text: _saved?.number ?? widget.initialPhone,
  );
  late String _dialCode = _saved?.dialCode ?? defaultCountryMarket.dialCode;
  bool _left = false;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  String get _phone =>
      programPhoneNumber(dialCode: _dialCode, typed: _number.text);

  void _report() {
    setState(() {});
    widget.onChanged(_phone);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wrong = _left && !programPhoneReady(_phone);
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchText(widget.title, variant: CatchTextVariant.labelAction),
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (focused) => setState(() => _left = !focused),
          child: AuthPhoneNumberField(
            inputKey: widget.inputKey,
            label: widget.title,
            placeholder: l10n.authPhoneFieldPlaceholder,
            controller: _number,
            countryCode: _dialCode,
            hasError: wrong,
            onCountryChanged: (code) {
              _dialCode = code;
              _report();
            },
            onChanged: (_) => _report(),
          ),
        ),
        if (wrong)
          CatchText(
            l10n.authInvalidPhoneNumber,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.danger,
          ),
      ],
    );
  }
}
