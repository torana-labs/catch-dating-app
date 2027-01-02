import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_box_layout.dart';
import 'package:catch_ui/src/components/catch_field_motion.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_section_part.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_marker.dart';
import 'package:material_ui/material_ui.dart';

/// A field whose value is picked, never typed: a label over the same box a
/// text field has, showing [text], that opens something on a tap.
///
/// `CatchDateField`, `CatchTimeField` and `CatchChoiceField` are made of it and
/// open their own pickers. Use it directly for a value with a picker of its
/// own, such as a place on a map. A screen reader hears one button with the
/// label and the value.
class CatchPickerField extends StatefulWidget with CatchOutlinedField {
  const CatchPickerField({
    super.key,
    required this.label,
    required this.text,
    required this.onOpen,
    this.onClear,
    this.help,
    this.error,
    this.optional = false,
    this.placeholder,
    this.icon,
    this.format,
    this.open = false,
  });

  final String label;

  /// The picked value as people read it; null shows the [placeholder].
  final String? text;

  /// Null locks the field.
  final VoidCallback? onOpen;

  /// Empties the field from a cross in the box, for a value that may be left
  /// out. It shows only while there is a value.
  final VoidCallback? onClear;
  final String? help;
  final String? error;
  final bool optional;

  /// What the empty box says; null says "Choose one".
  final String? placeholder;

  /// What opens; null is the chevron of a list.
  final IconData? icon;

  /// Puts a dot in this format's colour before [text].
  final CatchFormat? format;

  /// Whether the list it opens is showing, which the box draws as focus.
  final bool open;

  @override
  State<CatchPickerField> createState() => _CatchPickerFieldState();
}

class _CatchPickerFieldState extends State<CatchPickerField> {
  /// Focus reached with the keyboard. A tap shows what it opens instead.
  bool _keyboardFocused = false;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final copy = CatchCopyScope.of(context).field;
    final onOpen = widget.onOpen;
    final enabled = onOpen != null;
    final onClear = enabled && widget.text != null ? widget.onClear : null;
    final error = widget.error?.trim() ?? '';
    final text = widget.text;
    final placeholder =
        widget.placeholder ?? CatchCopyScope.of(context).chooseOne;
    final style = CatchTextStyles.fieldRowValue(
      context,
      color: text == null
          ? t.ink2
          : enabled
          ? t.ink
          : t.ink3,
    );
    final icon = widget.icon;
    final format = widget.format;
    final box = CatchFieldBoxLayout(
      copy: copy.label,
      label: widget.label,
      labelMaxLines: 3,
      labelMode: CatchFormScope.labelModeOf(
        context,
        field: null,
        optional: widget.optional,
        empty: text == null,
        error: error.isEmpty ? null : error,
      ),
      trailing: onClear != null
          ? IconButton(
              tooltip: copy.clearTooltip(widget.label),
              visualDensity: VisualDensity.standard,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints.tight(
                const Size.square(CatchSpacing.s6),
              ),
              style: IconButton.styleFrom(
                minimumSize: const Size.square(CatchSpacing.s6),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(
                CatchIcons.clear,
                size: CatchFieldTokens.largeGlyphExtent,
                color: t.ink3,
              ),
              onPressed: onClear,
            )
          : icon == null
          ? AnimatedRotation(
              turns: widget.open ? 0.5 : 0,
              duration: catchFieldMotionDuration(context, CatchMotion.base),
              curve: CatchMotion.standardCurve,
              child: Icon(
                CatchIcons.expand,
                size: CatchFieldTokens.disclosureGlyphExtent,
                color: t.ink3,
              ),
            )
          : Icon(icon, size: CatchIconSize.control, color: t.ink3),
      supportText: error.isEmpty ? widget.help : error,
      states: {
        if (error.isNotEmpty) WidgetState.error,
        if (!enabled) WidgetState.disabled,
        if (widget.open || _keyboardFocused) WidgetState.focused,
      },
      child: Semantics(
        container: true,
        button: true,
        enabled: enabled,
        label: widget.optional && CatchFormScope.saysOptional(context)
            ? copy.label.optionalSemantics(widget.label)
            : widget.label,
        value: text,
        hint: text == null ? placeholder : null,
        onTap: onOpen,
        excludeSemantics: true,
        child: Padding(
          // One line keeps a text field's height; a longer value wraps with
          // room around it.
          padding: const EdgeInsets.symmetric(vertical: CatchSpacing.s2),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            heightFactor: 1,
            child: format == null || text == null
                ? Text(text ?? placeholder, style: style)
                : Row(
                    spacing: CatchSpacing.s2,
                    children: [
                      CatchMarker(
                        size: CatchMarkerSize.lg,
                        tone: CatchMarkerTone.format,
                        format: format,
                      ),
                      Expanded(child: Text(text, style: style)),
                    ],
                  ),
          ),
        ),
      ),
    );
    final control = FocusableActionDetector(
      enabled: enabled,
      mouseCursor: enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onShowFocusHighlight: (focused) =>
          setState(() => _keyboardFocused = focused),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            onOpen?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onOpen,
        child: box,
      ),
    );
    // The space a text field keeps above and below itself, so the two line up
    // in any list.
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: CatchFieldTokens.boxRowVerticalPadding,
      ),
      child: control,
    );
  }
}
