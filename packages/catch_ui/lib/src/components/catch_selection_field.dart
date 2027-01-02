import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_box_layout.dart';
import 'package:catch_ui/src/components/catch_field_content_row_status.dart';
import 'package:catch_ui/src/components/catch_field_copy.dart';
import 'package:catch_ui/src/components/catch_field_row.dart';
import 'package:catch_ui/src/components/catch_field_trailing_row.dart';
import 'package:catch_ui/src/components/catch_menu.dart';
import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Field-owned selection menu, validation state, and labelled value.
///
/// It draws the same label and box as a text input ([CatchFieldBoxLayout]).
///
/// The enclosing field owns the supplied focus and menu controllers. This
/// renderer keeps the selected form value in sync when the caller changes
/// either the value or the available choices.
class CatchSelectionField extends StatefulWidget {
  const CatchSelectionField({
    super.key,
    required this.copy,
    required this.title,
    required this.values,
    required this.itemLabelBuilder,
    required this.menuController,
    required this.focusNode,
    this.value,
    this.onChanged,
    this.onValidate,
    this.enabled = true,
    this.showLabel = true,
    this.placeholder,
    this.leading,
    this.error,
    this.helperText,
    this.status = CatchFieldContentRowStatus.idle,
    required this.padding,
  });

  final CatchFieldCopy copy;
  final String? title;
  final List<Object?> values;
  final String Function(Object? item) itemLabelBuilder;
  final MenuController menuController;
  final FocusNode focusNode;
  final Object? value;
  final ValueChanged<Object?>? onChanged;
  final FormFieldValidator<Object?>? onValidate;
  final bool enabled;
  final bool showLabel;
  final String? placeholder;
  final Widget? leading;
  final String? error;
  final String? helperText;
  final CatchFieldContentRowStatus status;

  /// The row's inset around the box.
  final EdgeInsets padding;

  /// Room for a label at double text size.
  static const _labelMaxLines = 3;

  @override
  State<CatchSelectionField> createState() => _CatchSelectionFieldState();
}

class _CatchSelectionFieldState extends State<CatchSelectionField> {
  final _fieldKey = GlobalKey<FormFieldState<Object?>>();

  /// Focus reached with the keyboard, which the box shows as a text input
  /// shows its cursor. A tap shows the open menu instead.
  bool _keyboardFocused = false;

  @override
  void didUpdateWidget(CatchSelectionField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value &&
        listEquals(oldWidget.values, widget.values)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final field = _fieldKey.currentState;
      final value = _normalizedValue(widget.value);
      if (field != null && field.value != value) field.didChange(value);
    });
  }

  Object? _normalizedValue(Object? value) =>
      value != null && widget.values.contains(value) ? value : null;

  @override
  Widget build(BuildContext context) {
    return FormField<Object?>(
      key: _fieldKey,
      initialValue: _normalizedValue(widget.value),
      validator: (value) => widget.onValidate?.call(_normalizedValue(value)),
      enabled: widget.enabled,
      builder: (state) {
        final t = CatchTokens.of(context);
        final value = _normalizedValue(state.value);
        if (state.value != value) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final field = _fieldKey.currentState;
            if (field == null) return;
            // A caller update may already have replaced the selection during
            // this frame. Normalize the live value, not the builder snapshot.
            final currentValue = _normalizedValue(field.value);
            if (field.value != currentValue) {
              field.didChange(currentValue);
            }
          });
        }
        final rawError = widget.error ?? state.errorText;
        final error = rawError?.trim().isNotEmpty == true
            ? rawError!.trim()
            : null;
        final hasError = error != null;
        final supportText = error ?? widget.helperText;
        final ValueChanged<Object?>? onChanged =
            widget.enabled && widget.onChanged != null
            ? (next) {
                state.didChange(next);
                widget.onChanged?.call(next);
              }
            : null;
        final values = widget.values;
        final labelOf = widget.itemLabelBuilder;
        final label = value == null ? null : labelOf(value);
        final canOpen =
            widget.enabled && onChanged != null && values.isNotEmpty;

        final items = [
          for (final item in values)
            CatchMenuItem<Object?>(
              value: item,
              label: labelOf(item),
              selected: item == value,
              variant: CatchMenuItemVariant.choice,
            ),
        ];
        final placeholder =
            widget.placeholder ?? CatchCopyScope.of(context).chooseOne;
        final controller = widget.menuController;
        final VoidCallback? toggleMenu = canOpen
            ? () {
                widget.focusNode.requestFocus();
                controller.isOpen ? controller.close() : controller.open();
              }
            : null;

        // The menu opens from the field's own edges, so the inset around it
        // is outside the anchor but still takes the tap.
        return TapRegion(
          groupId: controller,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: toggleMenu,
            child: Padding(
              padding: widget.padding,
              child: CatchMenu<Object?>.anchored(
                controller: controller,
                items: items,
                onSelected: (item, _) => onChanged?.call(item),
                builder: (context, controller, _) {
                  final active =
                      controller.isOpen ||
                      _keyboardFocused ||
                      widget.status == CatchFieldContentRowStatus.active;
                  return Semantics(
                    container: true,
                    button: true,
                    enabled: canOpen,
                    label: widget.title,
                    value: label,
                    hint: label == null ? placeholder : null,
                    onTap: toggleMenu,
                    child: FocusableActionDetector(
                      enabled: canOpen,
                      focusNode: widget.focusNode,
                      mouseCursor: SystemMouseCursors.click,
                      onShowFocusHighlight: (focused) =>
                          setState(() => _keyboardFocused = focused),
                      actions: <Type, Action<Intent>>{
                        ActivateIntent: CallbackAction<ActivateIntent>(
                          onInvoke: (_) {
                            toggleMenu?.call();
                            return null;
                          },
                        ),
                      },
                      child: CatchFieldBoxLayout(
                        copy: widget.copy.label,
                        label: widget.showLabel ? widget.title : null,
                        labelMaxLines: CatchSelectionField._labelMaxLines,
                        leading: widget.leading == null
                            ? null
                            : IconTheme(
                                data: IconThemeData(
                                  color: hasError
                                      ? t.danger
                                      : active
                                      ? t.ink
                                      : t.ink2,
                                  size: CatchFieldRow.leadingSlotIconSize,
                                ),
                                child: widget.leading!,
                              ),
                        trailing: CatchFieldTrailingRow.rotatingChevron(
                          open: controller.isOpen,
                          color: t.ink3,
                        ),
                        supportText: supportText,
                        states: {
                          if (hasError) WidgetState.error,
                          if (!widget.enabled) WidgetState.disabled,
                          if (active) WidgetState.focused,
                        },
                        child: ExcludeSemantics(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final text = label ?? placeholder;
                              final style = CatchTextStyles.fieldRowValue(
                                context,
                                color: label == null
                                    ? t.ink2
                                    : widget.enabled
                                    ? t.ink
                                    : t.ink3,
                              );
                              // One line keeps the height of a text input's
                              // box. A longer choice wraps, with the room a
                              // multiline input leaves around its text.
                              final line = TextPainter(
                                text: TextSpan(text: text, style: style),
                                textDirection: Directionality.of(context),
                                textScaler: MediaQuery.textScalerOf(context),
                                maxLines: 1,
                              )..layout(maxWidth: constraints.maxWidth);
                              final wraps = line.didExceedMaxLines;
                              line.dispose();
                              return Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: wraps
                                      ? CatchFieldTokens
                                            .boxMultilineVerticalPadding
                                      : 0,
                                ),
                                child: Text(text, style: style),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
