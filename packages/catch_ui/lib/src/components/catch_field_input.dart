import 'dart:async';

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_box_layout.dart';
import 'package:catch_ui/src/components/catch_text_field_status.dart';
import 'package:catch_ui/src/components/catch_field_status_indicator.dart';
import 'package:catch_ui/src/components/catch_field_text_lines.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_text_input.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A line counts only its last characters before the limit: nobody needs a
/// count for a name. A paragraph counts from the start.
const _countedEnd = 20;

/// The box a typed field types in: `CatchTextField`, `CatchNumberField` and
/// `CatchStepperField` are made of it, and a page uses one of those.
///
/// The form's limits reach it by [field]: typing stops at the longest text, and
/// a `Form` above asks for the rest when it is sent. A screen reader hears one
/// text field with its label and whether it may be left out.
class CatchFieldInput extends StatefulWidget {
  const CatchFieldInput({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
    this.field,
    this.help,
    this.error,
    this.optional = false,
    this.example,
    this.minLines = 1,
    this.maxLines = 1,
    this.status = CatchTextFieldStatus.idle,
    this.autofocus = false,
    this.variant = CatchTextInputVariant.plain,
    this.onDone,
    this.onLeave,
    this.leading,
    this.trailing,
    this.prefix,
    this.suffix,
    this.textAlign = TextAlign.start,
    this.keyboardType,
    this.action,
    this.capitalization = TextCapitalization.none,
    this.formatters = const [],
    this.autofillHints,
  });

  final String label;
  final TextEditingController controller;

  /// Null locks the field.
  final ValueChanged<String>? onChanged;
  final Object? field;
  final String? help;
  final String? error;
  final bool optional;
  final String? example;

  /// How tall the text starts and how tall it grows; null grows with it.
  final int minLines;
  final int? maxLines;
  final CatchTextFieldStatus status;
  final bool autofocus;
  final CatchTextInputVariant variant;
  final ValueChanged<String>? onDone;
  final VoidCallback? onLeave;

  /// What stands in the box on either side of the text.
  final Widget? leading;
  final Widget? trailing;

  /// What the box writes itself, before and after the text.
  final String? prefix;
  final String? suffix;
  final TextAlign textAlign;
  final TextInputType? keyboardType;
  final TextInputAction? action;
  final TextCapitalization capitalization;
  final List<TextInputFormatter> formatters;
  final Iterable<String>? autofillHints;

  @override
  State<CatchFieldInput> createState() => _CatchFieldInputState();
}

class _CatchFieldInputState extends State<CatchFieldInput> {
  final _focusNode = FocusNode();
  bool _focused = false;

  /// The box keeps the tick's place once it had one, so its fading out moves
  /// nothing.
  late bool _hasStatus = widget.status != CatchTextFieldStatus.idle;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(CatchFieldInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status == widget.status) return;
    _hasStatus = true;
    final copy = CatchCopyScope.of(context).field;
    final said = switch (widget.status) {
      CatchTextFieldStatus.idle => null,
      CatchTextFieldStatus.saving => copy.savingSemanticLabel,
      CatchTextFieldStatus.saved => copy.savedSemanticLabel,
    };
    if (said == null) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        said,
        Directionality.of(context),
      ),
    );
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  /// Locking and unlocking speak up here too, and neither is leaving.
  void _focusChanged() {
    if (_focused == _focusNode.hasFocus) return;
    setState(() => _focused = !_focused);
    if (!_focused) widget.onLeave?.call();
  }

  @override
  Widget build(BuildContext context) {
    final copy = CatchCopyScope.of(context).field;
    final limits = CatchFormScope.limitsOf(context, widget.field);
    return FormField<String>(
      initialValue: widget.controller.text,
      validator: (_) => limits.problemWith(
        widget.controller.text,
        label: widget.label,
        copy: copy.validation,
      ),
      enabled: widget.onChanged != null,
      builder: (state) {
        final t = CatchTokens.of(context);
        final enabled = widget.onChanged != null;
        final given = widget.error?.trim() ?? '';
        final error = given.isEmpty ? state.errorText : given;
        final paragraph = widget.minLines > 1;
        final multiline = widget.maxLines != 1;
        final longest = limits.maxLength;
        final length = widget.controller.text.characters.length;
        final style =
            CatchTextStyles.fieldRowValue(
              context,
              color: enabled ? t.ink : t.ink3,
            ).apply(
              // The box's line is a fixed height whatever the text's size.
              heightFactor: multiline
                  ? CatchFieldTokens.boxMultilineLineExtent /
                        CatchFieldTokens.valueLineExtent
                  : 1,
            );
        // The example, prefix and suffix read as one line with the value.
        final quiet = style.copyWith(color: t.ink2);
        final labelMode = CatchFormScope.labelModeOf(
          context,
          field: widget.field,
          optional: widget.optional,
          empty: widget.controller.text.trim().isEmpty,
          error: given.isEmpty ? null : given,
        );
        final input = CatchTextInput(
          inputKey: const ValueKey<String>('catch-field-text-entry'),
          controller: widget.controller,
          focusNode: _focusNode,
          status: enabled
              ? CatchTextInputStatus.enabled
              : CatchTextInputStatus.disabled,
          variant: widget.variant,
          autofocus: widget.autofocus,
          keyboardType: widget.keyboardType,
          textInputAction: widget.action ?? TextInputAction.done,
          textCapitalization: widget.capitalization,
          inputFormatters: widget.formatters,
          // It stops the typing and tells a screen reader how long it may be.
          maxLength: longest,
          autofillHints: widget.autofillHints,
          minLines: paragraph ? widget.minLines : null,
          // Large text makes the box as tall as its words, so no line is cut.
          maxLines: multiline
              ? catchFieldTextLines(context, widget.maxLines).maxLines
              : 1,
          textAlign: widget.textAlign,
          textAlignVertical: multiline ? null : TextAlignVertical.center,
          style: style,
          cursorColor: t.primary,
          onTapOutside: (_) => _focusNode.unfocus(),
          onChanged: (text) {
            state.didChange(text);
            widget.onChanged?.call(text);
          },
          onSubmitted: widget.onDone,
          decoration: InputDecoration(
            isCollapsed: true,
            filled: false,
            counterText: '',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            // `always` keeps a prefix such as ₹ or @ in front of the example,
            // instead of an empty gap where the prefix would be.
            floatingLabelBehavior: FloatingLabelBehavior.always,
            hint: widget.example == null
                ? null
                : ExcludeSemantics(child: Text(widget.example!, style: quiet)),
            prefixText: widget.prefix,
            prefixStyle: quiet,
            suffixText: widget.suffix,
            suffixStyle: quiet,
          ),
        );
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape):
                _focusNode.unfocus,
          },
          // The label and the box's edges are the field too.
          child: TextFieldTapRegion(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: enabled ? _focusNode.requestFocus : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: CatchFieldTokens.boxRowVerticalPadding,
                ),
                child: CatchFieldBoxLayout(
                  copy: copy.label,
                  label: widget.label,
                  labelMode: labelMode,
                  labelMaxLines: 3,
                  leading: widget.leading,
                  trailing: _hasStatus && error == null
                      ? CatchFieldStatusIndicator(
                          status: widget.status,
                          savingSemanticLabel: copy.savingSemanticLabel,
                          savedSemanticLabel: copy.savedSemanticLabel,
                        )
                      : widget.trailing,
                  supportText: error ?? widget.help,
                  counterText:
                      longest != null &&
                          (_focused || error != null) &&
                          (paragraph || longest - length <= _countedEnd)
                      ? '$length / $longest'
                      : null,
                  states: {
                    if (error != null) WidgetState.error,
                    if (!enabled) WidgetState.disabled,
                    if (_focused) WidgetState.focused,
                  },
                  contentPadding: multiline
                      ? CatchFieldTokens.boxMultilineVerticalPadding
                      : 0,
                  crossAxisAlignment: multiline
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  // The visible label is out of the semantics tree, so the box
                  // names itself once.
                  child: Semantics(
                    container: true,
                    label: labelMode.isOptional
                        ? copy.label.optionalSemantics(widget.label)
                        : widget.label,
                    child: input,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
