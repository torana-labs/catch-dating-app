import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_box_layout.dart';
import 'package:catch_ui/src/components/catch_field_country_code_picker.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_text_input.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A phone number: a grey chip with the country's dial code, then the number
/// itself, in one box under one label.
///
/// The chip opens the country list. [number] is what follows the dial code, in
/// digits; a pasted space or dash is dropped. A number that brings its own code
/// reaches [onChanged] with its plus, for the caller to split. Focus and error draw on the whole
/// box, and at large text the number takes a line of its own.
class CatchPhoneField extends StatefulWidget with CatchOutlinedField {
  const CatchPhoneField({
    super.key,
    required this.label,
    required this.number,
    required this.dialCode,
    required this.country,
    required this.countries,
    required this.countryLabel,
    required this.onChanged,
    required this.onCountry,
    this.pinned = const [],
    this.field,
    this.help,
    this.error,
    this.optional = false,
    this.example,
    this.autofocus = false,
    this.onDone,
  });

  final String label;
  final String number;

  /// What the chip shows, such as "+91".
  final String dialCode;

  /// The chosen one of [countries], by the caller's code for it.
  final String? country;
  final List<CatchSelectionMenuItem<String>> countries;

  /// Names the chip and its list, such as "Country code".
  final String countryLabel;

  /// Null locks the field, its chip included.
  final ValueChanged<String>? onChanged;
  final ValueChanged<String> onCountry;

  /// The countries most people want, over the rest.
  final List<String> pinned;

  /// What the form calls this field; it finds how long a number may be by it.
  final Object? field;
  final String? help;
  final String? error;
  final bool optional;

  /// A number that shows the shape wanted, seen while the box is empty.
  final String? example;
  final bool autofocus;

  /// The keyboard's done key, when it does something.
  final ValueChanged<String>? onDone;

  /// The most digits a number has anywhere, its dial code aside.
  static const maxDigits = 15;

  @override
  State<CatchPhoneField> createState() => _CatchPhoneFieldState();
}

class _CatchPhoneFieldState extends State<CatchPhoneField> {
  late final _controller = TextEditingController(text: widget.number);
  final _focusNode = FocusNode(debugLabel: 'CatchPhoneField');

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(CatchPhoneField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.number == _controller.text) return;
    _controller.value = TextEditingValue(
      text: widget.number,
      selection: TextSelection.collapsed(offset: widget.number.length),
    );
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChanged() => setState(() {});

  /// Digits, and a plus before the first of them.
  static TextEditingValue _digits(TextEditingValue _, TextEditingValue typed) {
    final plus = typed.text.trimLeft().startsWith('+');
    final digits = FilteringTextInputFormatter.digitsOnly.formatEditUpdate(
      typed,
      typed,
    );
    return plus
        ? TextEditingValue(
            text: '+${digits.text}',
            selection: TextSelection.collapsed(offset: digits.text.length + 1),
          )
        : digits;
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final copy = CatchCopyScope.of(context).field;
    final onChanged = widget.onChanged;
    final enabled = onChanged != null;
    final error = widget.error?.trim() ?? '';
    final ownLine = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    // The chip brings its own margin, so it takes back the box's.
    const pull = CatchFieldTokens.boxHorizontalPadding;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final chip = Transform.translate(
      offset: Offset(rtl ? pull : -pull, 0),
      child: CatchFieldCountryCodePicker(
        title: widget.countryLabel,
        dialCode: widget.dialCode,
        country: widget.country,
        countries: widget.countries,
        pinned: widget.pinned,
        onChanged: enabled ? widget.onCountry : null,
      ),
    );
    final input = Semantics(
      label: widget.optional && CatchFormScope.saysOptional(context)
          ? copy.label.optionalSemantics(widget.label)
          : widget.label,
      child: CatchTextInput(
        controller: _controller,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        status: enabled
            ? CatchTextInputStatus.enabled
            : CatchTextInputStatus.disabled,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.telephoneNumberNational],
        inputFormatters: [
          TextInputFormatter.withFunction(_digits),
          LengthLimitingTextInputFormatter(
            CatchFormScope.limitsOf(context, widget.field).maxLength ??
                CatchPhoneField.maxDigits,
          ),
        ],
        textAlignVertical: TextAlignVertical.center,
        style: CatchTextStyles.fieldRowValue(
          context,
          color: enabled ? t.ink : t.ink3,
        ),
        cursorColor: t.primary,
        decoration: InputDecoration(
          isCollapsed: true,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: CatchSpacing.s3),
          hintText: widget.example,
          hintStyle: CatchTextStyles.fieldRowValue(context, color: t.ink2),
        ),
        onTapOutside: (_) => _focusNode.unfocus(),
        onChanged: onChanged,
        onSubmitted: widget.onDone,
      ),
    );
    // The space a text field keeps above and below itself, so the two line up
    // in any list.
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: CatchFieldTokens.boxRowVerticalPadding,
      ),
      child: CatchFieldBoxLayout(
        copy: copy.label,
        label: widget.label,
        labelMaxLines: 3,
        labelMode: CatchFormScope.labelModeOf(
          context,
          field: widget.field,
          optional: widget.optional,
          empty: widget.number.isEmpty,
          error: error.isEmpty ? null : error,
        ),
        supportText: error.isEmpty ? widget.help : error,
        states: {
          if (error.isNotEmpty) WidgetState.error,
          if (!enabled) WidgetState.disabled,
          if (_focusNode.hasFocus) WidgetState.focused,
        },
        child: ownLine
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [chip, input],
              )
            : Row(
                children: [
                  chip,
                  Expanded(child: input),
                ],
              ),
      ),
    );
  }
}
