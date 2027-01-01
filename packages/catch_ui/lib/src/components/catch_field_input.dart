part of 'catch_field.dart';

/// A one-line field counts only its last characters before the limit: nobody
/// needs a count for a name. Longer text counts from the start.
const _countedEnd = 20;

/// How a [CatchFieldInput] stands in its field.
enum CatchFieldInputMode {
  /// A box that can be typed in at any time.
  box,

  /// A closed row that shows its value.
  row,

  /// An empty, closed row that offers to add a value.
  addRow,

  /// A row open for editing, which keeps its value until Done.
  openRow,
}

/// Native input, validation, and text-entry chrome owned by a CatchField.
///
/// The field keeps the controller, focus, dismissal and save orchestration.
class CatchFieldInput extends StatelessWidget {
  const CatchFieldInput({
    super.key,
    required this.configuration,
    required this.copy,
    required this.formFieldKey,
    required this.controller,
    required this.focusNode,
    required this.tapRegionGroupId,
    required this.onValidationErrorChanged,
    required this.onSubmitted,
    required this.mode,
    required this.states,
    required this.emptyValueText,
    required this.inputHintText,
    required this.addTextSpan,
    this.leading,
    this.trailing,
  });

  final CatchField configuration;
  final CatchFieldCopy copy;
  final GlobalKey<FormFieldState<String>> formFieldKey;
  final TextEditingController controller;
  final FocusNode focusNode;
  final Object tapRegionGroupId;
  final ValueChanged<bool> onValidationErrorChanged;
  final ValueChanged<String> onSubmitted;

  final CatchFieldInputMode mode;
  final Set<WidgetState> states;
  final String? emptyValueText;
  final String? inputHintText;
  final TextSpan addTextSpan;

  /// Field-owned leading and trailing slots drawn inside an outlined box.
  final Widget? leading;
  final Widget? trailing;

  bool get _obscured =>
      configuration.inputVariant == CatchTextInputVariant.obscured;
  bool get _enabled => !configuration.states.contains(WidgetState.disabled);

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final hintText = mode == CatchFieldInputMode.row
        ? emptyValueText ?? inputHintText
        : inputHintText;
    final addHint = mode == CatchFieldInputMode.addRow
        ? Text.rich(
            addTextSpan,
            style: CatchTextStyles.fieldRowValue(context, color: t.ink3),
            maxLines: catchFieldTextLines(context, 1).maxLines,
            overflow: catchFieldTextLines(context, 1).overflow,
          )
        : null;
    final addSemanticLabel = emptyValueText == null
        ? null
        : configuration.labelMode.isOptional &&
              CatchFormScope.saysOptional(context)
        ? copy.label.optionalSemantics(emptyValueText!)
        : emptyValueText;
    final semanticLabel = mode == CatchFieldInputMode.addRow
        ? addSemanticLabel ?? configuration.title
        : configuration.title;

    return FormField<String>(
      key: formFieldKey,
      initialValue: controller.text,
      validator: (value) => CatchContractFieldPolicy.validateText(
        copy: copy.validation,
        label: configuration.title ?? '',
        value: value ?? '',
        contract: configuration.contract,
        explicitValidator: configuration.onValidate,
      ),
      enabled: _enabled,
      builder: (state) {
        final t = CatchTokens.of(context);
        final rawError =
            configuration.errorText ?? configuration.error ?? state.errorText;
        final error = rawError?.trim().isNotEmpty == true
            ? rawError!.trim()
            : null;
        final hasError = error != null;
        onValidationErrorChanged(state.hasError);
        final supportText = _isRow ? null : error ?? configuration.helperText;

        // An outlined box keeps its visible label out of the semantics tree,
        // so the native input names the field and its optional state once.
        final announcesOptional = _outlined
            ? configuration.labelMode.isOptional
            : configuration.labelMode == CatchFieldLabelTextMode.hiddenOptional;
        final effectiveSemanticLabel =
            announcesOptional &&
                semanticLabel != null &&
                CatchFormScope.saysOptional(context)
            ? copy.label.optionalSemantics(semanticLabel)
            : semanticLabel;

        final effectiveFocused =
            focusNode.hasFocus ||
            configuration.states.contains(WidgetState.focused);
        final multiline =
            addHint == null &&
            !_obscured &&
            (configuration.maxLines != 1 || (configuration.minLines ?? 1) > 1);
        final multilineValueStyle =
            CatchTextStyles.fieldRowValue(
              context,
              color: _enabled ? t.ink : t.ink3,
            ).apply(
              // The box's line is a fixed height whatever the text's size.
              heightFactor: _outlined
                  ? CatchFieldTokens.boxMultilineLineExtent /
                        CatchFieldTokens.valueLineExtent
                  : CatchFieldTokens.multilineValueLineHeight /
                        CatchFieldTokens.valueLineHeight,
            );
        final inputStyle = multiline
            ? multilineValueStyle
            : CatchTextStyles.fieldRowValue(
                context,
                color: _enabled ? t.ink : t.ink3,
              );
        // The hint, prefix and suffix read as one line with the value, so they
        // inherit every typography attribute from it. Only the color differs.
        final affixStyle = inputStyle.copyWith(color: t.ink2);
        // Large text makes the box as tall as its words, so no line is cut.
        final textLines = catchFieldTextLines(context, configuration.maxLines);
        final textField = CatchTextInput(
          inputKey: const ValueKey<String>('catch-field-text-entry'),
          groupId: tapRegionGroupId,
          controller: controller,
          focusNode: focusNode,
          status: _enabled
              ? CatchTextInputStatus.enabled
              : CatchTextInputStatus.disabled,
          mode: !_isRow
              ? configuration.inputMode
              : mode == CatchFieldInputMode.openRow && _enabled
              ? CatchTextInputMode.editable
              : CatchTextInputMode.inactiveWithoutSelection,
          autofocus: configuration.autofocus,
          keyboardType: configuration.keyboardType,
          textInputAction:
              configuration.textInputAction ?? TextInputAction.done,
          textCapitalization: configuration.textCapitalization,
          inputFormatters: CatchContractFieldPolicy.effectiveInputFormatters(
            configuration.contract,
            configuration.inputFormatters,
            explicitMaxLength: configuration.maxLength,
          ),
          autofillHints: configuration.autofillHints,
          variant: configuration.inputVariant,
          maxLines: _obscured || addHint != null
              ? 1
              : multiline
              ? textLines.maxLines
              : configuration.maxLines,
          minLines: addHint != null ? null : configuration.minLines,
          maxLength: configuration.maxLength,
          textAlign: configuration.textAlign,
          textAlignVertical: addHint != null
              ? TextAlignVertical.center
              : _textAlignVertical,
          onTap: configuration.onTap,
          onTapOutside: _isRow ? null : (_) => focusNode.unfocus(),
          onChanged: (value) {
            state.didChange(value);
            configuration.onChanged?.call(value);
          },
          onSubmitted: onSubmitted,
          style: inputStyle,
          cursorColor: t.primary,
          decoration: InputDecoration(
            counterText: '',
            isDense: true,
            isCollapsed: true,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            // With the title above the box there is no label to float, and
            // `always` keeps a prefix such as ₹ or @ in front of the hint
            // instead of an empty gap where the prefix would be.
            floatingLabelBehavior: FloatingLabelBehavior.always,
            hint: addHint != null
                ? ExcludeSemantics(child: addHint)
                : hintText != null
                ? ExcludeSemantics(child: Text(hintText, style: affixStyle))
                : null,
            prefixText: configuration.prefixText,
            prefixStyle: affixStyle,
            suffixText: configuration.suffixText,
            suffixStyle: affixStyle,
            prefixIconConstraints: _iconConstraints,
            prefixIcon: _usesRowPrefixIcon || configuration.leading == null
                ? null
                : IconTheme(
                    data: IconThemeData(color: t.ink3, size: CatchIconSize.md),
                    child: configuration.leading!,
                  ),
            suffixIconConstraints: _iconConstraints,
            suffixIcon:
                _usesRowTextEntryTrailing ||
                    (!configuration.showClearButton &&
                        configuration.trailing == null)
                ? null
                : CatchFieldTrailingRow.inputSuffix(
                    controller: controller,
                    clearTooltip: copy.clearTooltip(_title),
                    trailing: configuration.trailing,
                    showClearButton: configuration.showClearButton,
                    onChanged: configuration.onChanged,
                  ),
          ),
        );
        // Keep the label separate from neighboring row captions while letting
        // the native input manage its descendant semantics.
        final input = Semantics(
          container: true,
          label: effectiveSemanticLabel ?? _title,
          child: textField,
        );
        if (_isRow) return input;

        final length = controller.text.characters.length;
        final counterText = switch (configuration.maxLength) {
          final limit?
              when (_focused ||
                      configuration.states.contains(WidgetState.focused) ||
                      hasError) &&
                  (multiline || limit - length <= _countedEnd) =>
            '$length / $limit',
          _ => null,
        };

        if (_outlined) {
          return CatchFieldBoxLayout(
            copy: copy.label,
            label: configuration.labelMode.showsLabel ? _title : null,
            labelMode: configuration.labelMode,
            labelMaxLines: configuration.titleMaxLines,
            leading: leading,
            trailing: trailing,
            supportText: supportText,
            counterText: counterText,
            states: {
              if (hasError) WidgetState.error,
              if (!_enabled) WidgetState.disabled,
              if (effectiveFocused) WidgetState.focused,
            },
            contentPadding: multiline
                ? CatchFieldTokens.boxMultilineVerticalPadding
                : 0,
            crossAxisAlignment: multiline
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            child: input,
          );
        }

        final body = CatchFieldContentRow.value(
          labelCopy: copy.label,
          supportText: supportText,
          counterText: counterText,
          status: hasError
              ? CatchFieldContentRowStatus.error
              : _active
              ? CatchFieldContentRowStatus.active
              : CatchFieldContentRowStatus.idle,
          body: input,
        );
        if (MediaQuery.maybeOf(context)?.disableAnimations == true) {
          return body;
        }
        return AnimatedSize(
          duration: catchFieldMotionDuration(context, CatchMotion.base),
          curve: CatchMotion.standardCurve,
          alignment: Alignment.topCenter,
          child: body,
        );
      },
    );
  }

  bool get _active => states.contains(WidgetState.selected);
  bool get _focused => states.contains(WidgetState.focused);
  String? get _title => configuration.title;

  bool get _isRow => mode != CatchFieldInputMode.box;

  /// Always-editable entry draws the canvas form box; rows and the floating
  /// search entry keep theirs.
  bool get _outlined => !_isRow && !_compactTextEntry;
  bool get _compactTextEntry =>
      configuration.size == CatchFieldSize.floating &&
      !configuration.labelMode.showsLabel;
  bool get _usesRowPrefixIcon =>
      !_compactTextEntry &&
      configuration.labelMode.showsLabel &&
      configuration.leading != null;
  bool get _usesRowTextEntryTrailing =>
      !_compactTextEntry &&
      (configuration.showClearButton || configuration.trailing != null);
  BoxConstraints? get _iconConstraints {
    if (configuration.maxLines != 1 || configuration.minLines != null) {
      return null;
    }

    final extent = CatchControlMetrics.iconExtent(_controlSize);
    return CatchControlMetrics.squareConstraints(extent);
  }

  CatchControlSurfaceSize get _controlSize {
    return switch (configuration.size) {
      CatchFieldSize.floating => CatchControlSurfaceSize.floating,
      CatchFieldSize.md => CatchControlSurfaceSize.md,
    };
  }

  TextAlignVertical? get _textAlignVertical {
    if (configuration.maxLines != 1 || configuration.minLines != null) {
      return null;
    }
    return TextAlignVertical.center;
  }
}
