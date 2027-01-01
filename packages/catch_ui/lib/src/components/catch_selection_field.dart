import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_box_layout.dart';
import 'package:catch_ui/src/components/catch_field_content_row.dart';
import 'package:catch_ui/src/components/catch_field_content_row_mode.dart';
import 'package:catch_ui/src/components/catch_field_content_row_status.dart';
import 'package:catch_ui/src/components/catch_field_copy.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_mode.dart';
import 'package:catch_ui/src/components/catch_field_row.dart';
import 'package:catch_ui/src/components/catch_field_size.dart';
import 'package:catch_ui/src/components/catch_field_support_row_tone.dart';
import 'package:catch_ui/src/components/catch_field_trailing_row.dart';
import 'package:catch_ui/src/components/catch_menu.dart';
import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_control_surface.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Field-owned selection menu, validation state, and labelled value.
///
/// With [boxPadding] it draws the same label and box as a text input
/// ([CatchFieldBoxLayout]); without, the unlabelled floating row.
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
    this.size = CatchFieldSize.md,
    this.placeholder,
    this.leading,
    this.error,
    this.helperText,
    this.helperTone = CatchFieldSupportRowTone.neutral,
    this.status = CatchFieldContentRowStatus.idle,
    this.boxPadding,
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
  final CatchFieldSize size;
  final String? placeholder;
  final Widget? leading;
  final String? error;
  final String? helperText;
  final CatchFieldSupportRowTone helperTone;
  final CatchFieldContentRowStatus status;

  /// The row's inset around the outlined box; null draws no box.
  final EdgeInsets? boxPadding;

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
    final controlSize = switch (widget.size) {
      CatchFieldSize.floating => CatchControlSurfaceSize.floating,
      CatchFieldSize.compact => CatchControlSurfaceSize.compact,
      CatchFieldSize.md => CatchControlSurfaceSize.md,
    };
    final rowConstraints = BoxConstraints(
      minHeight: CatchControlMetrics.minHeight(controlSize),
    );
    final containerOwnsGutter =
        CatchFieldGeometryScope.gutterOwnershipOf(context) ==
        CatchFieldGeometryScopeMode.container;
    final rowPadding = containerOwnsGutter
        ? const EdgeInsets.symmetric(
            vertical: CatchFieldTokens.rowVerticalPadding,
          )
        : const EdgeInsets.fromLTRB(
            CatchFieldTokens.rowHorizontalPadding,
            CatchFieldTokens.rowVerticalPadding,
            CatchFieldTokens.rowHorizontalPadding,
            CatchFieldTokens.rowVerticalPadding,
          );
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

        final boxPadding = widget.boxPadding;
        if (boxPadding != null) {
          // The menu opens from the field's own edges, so the inset around it
          // is outside the anchor but still takes the tap.
          return TapRegion(
            groupId: controller,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: toggleMenu,
              child: Padding(
                padding: boxPadding,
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
                            topPadding: 0,
                          ),
                          supportText: supportText,
                          helperTone: widget.helperTone,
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
        }

        return CatchMenu<Object?>.anchored(
          controller: controller,
          items: items,
          onSelected: (item, _) => onChanged?.call(item),
          builder: (context, controller, child) {
            return Semantics(
              button: true,
              enabled: canOpen,
              label: widget.title,
              value: label,
              child: Focus(
                focusNode: widget.focusNode,
                child: CatchFieldRow.standard(
                  onTap: toggleMenu,
                  constraints: rowConstraints,
                  padding: rowPadding,
                  leading: widget.leading == null
                      ? null
                      : IconTheme(
                          data: IconThemeData(
                            color: widget.enabled ? t.ink2 : t.ink3,
                            size: CatchFieldRow.leadingSlotIconSize,
                          ),
                          child: widget.leading!,
                        ),
                  body: CatchFieldContentRow.value(
                    labelCopy: widget.copy.label,
                    helperTone: widget.helperTone,
                    value: label ?? placeholder,
                    supportText: supportText,
                    status: hasError
                        ? CatchFieldContentRowStatus.error
                        : widget.status,
                    mode: label == null
                        ? CatchFieldContentRowMode.placeholder
                        : CatchFieldContentRowMode.value,
                    valueStyle: CatchTextStyles.fieldRowValue(
                      context,
                      color: label == null || !widget.enabled ? t.ink3 : t.ink,
                    ),
                  ),
                  trailing: CatchFieldTrailingRow.rotatingChevron(
                    open: controller.isOpen,
                    color: t.ink3,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
