import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_chip_mode.dart';
import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

enum _CatchChipVariant { selectable, choice, removable, filter }

/// A choice chip's height: md 38 by default, sm 32 with 13 px type.
enum CatchChipSize { md, sm }

/// Canonical compact-label primitive for choices and removable values. Words that
/// only say something are text, or a badge for a status.
///
/// Choose the constructor that matches the chip's interaction contract:
///
/// - [CatchChip.filter] is a plain action chip with no selected state, such
///   as "Add a tag". The system toggling filter chip is [CatchChip.choice]
///   with [CatchChipMode.multiple].
/// - [CatchChip.selectable] is a parent-owned independent binary choice or one
///   member of a multi-select set. Scalar scope, lifecycle, and mode rows use
///   `CatchChoiceInput` or a selection sheet instead.
/// - [CatchChip.choice] is a checked member of a form or disclosure input.
/// - [CatchChip.removable] exposes one removal action across the whole chip.
class CatchChip extends StatefulWidget {
  /// A plain action chip with no selected state: "Add a tag", "Short answer".
  const CatchChip.filter({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    Widget? leading,
    CatchChipSize size = CatchChipSize.md,
    String? semanticsLabel,
  }) : this._(
         key: key,
         variant: _CatchChipVariant.filter,
         label: label,
         leading: leading,
         onTap: onPressed,
         enabled: onPressed != null,
         size: size,
         semanticsLabel: semanticsLabel,
       );

  const CatchChip.selectable({
    Key? key,
    required String label,
    required bool selected,
    required ValueChanged<bool> onChanged,
    CatchContractFieldConstraints? contract,
    String? contractValue,
    // Why the choice has no contract. The form inventory reads it where the
    // chip is written; nothing draws it.
    String? contractExemption,
    bool enabled = true,
    Widget? leading,
    Color? accent,
    String? semanticsLabel,
  }) : this._(
         key: key,
         variant: _CatchChipVariant.selectable,
         label: label,
         leading: leading,
         selected: selected,
         onChanged: onChanged,
         contract: contract,
         contractValue: contractValue,
         enabled: enabled,
         accent: accent,
         semanticsLabel: semanticsLabel,
       );

  /// One checked choice in a caller-owned single or multiple selection input.
  /// A null action disables the choice without losing its checked semantics.
  ///
  /// The system Chip with `kind="choice"`: a [dot] puts an event format's
  /// colour before the label, and [colourWhenSelected] fills a selected chip
  /// with that colour instead of ink, with a check where the dot was. [size] sm is the 32 px chip. A [count]
  /// follows the label, muted; [leading] goes before it when there is no dot.
  const CatchChip.choice({
    Key? key,
    required String label,
    required bool selected,
    required CatchChipMode mode,
    required VoidCallback? onPressed,
    Color? accent,
    String? semanticsLabel,
    CatchFormat? dot,
    bool colourWhenSelected = false,
    CatchChipSize size = CatchChipSize.md,
    int? count,
    Widget? leading,
  }) : this._(
         key: key,
         variant: _CatchChipVariant.choice,
         count: count,
         leading: leading,
         label: label,
         selected: selected,
         mode: mode,
         onTap: onPressed,
         enabled: onPressed != null,
         accent: accent,
         semanticsLabel: semanticsLabel,
         dot: dot,
         colourWhenSelected: colourWhenSelected,
         size: size,
       );

  const CatchChip.removable({
    Key? key,
    required String label,
    required VoidCallback onRemove,
    bool enabled = true,
    Widget? leading,
    String? semanticsLabel,
  }) : this._(
         key: key,
         variant: _CatchChipVariant.removable,
         label: label,
         leading: leading,
         onRemove: onRemove,
         enabled: enabled,
         semanticsLabel: semanticsLabel,
       );

  const CatchChip._({
    super.key,
    required this._variant,
    required this.label,
    this.leading,
    this.selected = false,
    this.enabled = true,
    this.accent,
    this.mode,
    this._onChanged,
    this.onTap,
    this._onRemove,
    this._semanticsLabel,
    this._contract,
    this._contractValue,
    this._dot,
    this._colourWhenSelected = false,
    this._size = CatchChipSize.md,
    this._count,
  });

  final _CatchChipVariant _variant;
  final CatchFormat? _dot;
  final bool _colourWhenSelected;
  final CatchChipSize _size;
  final int? _count;
  final CatchChipMode? mode;
  final String label;
  final Widget? leading;
  final bool selected;
  final bool enabled;
  final Color? accent;
  final ValueChanged<bool>? _onChanged;
  final VoidCallback? onTap;
  final VoidCallback? _onRemove;
  final String? _semanticsLabel;
  final CatchContractFieldConstraints? _contract;
  final String? _contractValue;

  @override
  State<CatchChip> createState() => _CatchChipState();
}

class _CatchChipState extends State<CatchChip> {
  static const double _pressedScale = 0.97;

  bool _pressed = false;
  bool _focused = false;
  bool _hovered = false;

  VoidCallback? get _onPressed {
    if (!widget.enabled) return null;
    return switch (widget._variant) {
      _CatchChipVariant.selectable => () => widget._onChanged!(
        !widget.selected,
      ),
      _CatchChipVariant.choice || _CatchChipVariant.filter => widget.onTap,
      _CatchChipVariant.removable => widget._onRemove,
    };
  }

  @override
  void didUpdateWidget(CatchChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _pressed = false;
      _focused = false;
    }
  }

  void _setPressed(bool value) {
    if (!widget.enabled || value == _pressed) return;
    setState(() => _pressed = value);
  }

  Color _inkForFill(CatchTokens tokens, Color fill) {
    if (fill == tokens.primary) return tokens.primaryInk;
    return ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? CatchTokens.editorialWhite
        : CatchTokens.editorialBlack;
  }

  @override
  Widget build(BuildContext context) {
    final allowedContractValues =
        widget._contract?.enumValues ?? widget._contract?.itemEnumValues;
    assert(
      widget._contract == null ||
          widget._contractValue == null ||
          allowedContractValues == null ||
          allowedContractValues.contains(widget._contractValue),
      'CatchChip.selectable value must be allowed by its contract.',
    );
    final t = CatchTokens.of(context);
    final label = widget.label;
    final radius = BorderRadius.circular(CatchRadius.pill);
    final duration = MediaQuery.maybeOf(context)?.disableAnimations == true
        ? Duration.zero
        : CatchMotion.fast;

    late final Color background;
    late final Color foreground;
    late final Color border;
    late final Widget? leading;
    late final TextStyle textStyle;
    late final EdgeInsetsGeometry padding;

    final small = widget._size == CatchChipSize.sm;
    switch (widget._variant) {
      case _CatchChipVariant.removable:
      case _CatchChipVariant.filter:
        background = t.surface;
        foreground = t.ink;
        border = t.line2;
        leading = widget.leading;
        textStyle = small
            ? _smallLabel(foreground)
            : CatchTextStyles.titleS(context, color: foreground);
        padding = small
            ? _smallPadding
            : const EdgeInsets.symmetric(
                horizontal: CatchSpacing.micro14,
                vertical: CatchSpacing.s2,
              );
        break;
      case _CatchChipVariant.selectable:
      case _CatchChipVariant.choice:
        final dot = widget._dot;
        final formatFill =
            widget._colourWhenSelected && dot != null && widget.selected;
        final accent = formatFill ? dot.accent : widget.accent ?? t.primary;
        background = widget.selected ? accent : t.surface;
        foreground = formatFill
            ? dot.ink
            : widget.selected
            ? _inkForFill(t, accent)
            : t.ink;
        border = widget.selected ? Colors.transparent : t.line2;
        // A selected chip shows by its fill alone, as the system draws it:
        // no tick and no shadow. A chip filled with its format's colour would
        // hide the dot, so a check takes the dot's place.
        leading = formatFill
            ? const _ChipDot.check()
            : dot != null
            ? _ChipDot(
                color: dot.accent,
                ring: widget.selected ? foreground : null,
              )
            : widget.leading;
        textStyle = small
            ? _smallLabel(foreground)
            : CatchTextStyles.titleS(context, color: foreground);
        padding = small
            ? _smallPadding
            : const EdgeInsets.symmetric(
                horizontal: CatchSpacing.s4,
                vertical: CatchSpacing.s2,
              );
        break;
    }

    final trailing = widget._variant == _CatchChipVariant.removable
        ? Icon(CatchIcons.close, color: foreground, size: CatchIconSize.sm)
        : null;
    final semanticBorder = _focused
        ? CatchBorder.resolve(t, CatchBorderRole.focus)
        : (widget._variant == _CatchChipVariant.selectable ||
                  widget._variant == _CatchChipVariant.choice) &&
              widget.selected
        ? CatchBorder.resolve(
            t,
            CatchBorderRole.selected,
            color: widget._colourWhenSelected
                ? widget._dot?.accent ?? widget.accent
                : widget.accent,
          )
        : border != Colors.transparent
        ? CatchBorder.interactive(
            t,
            !widget.enabled
                ? CatchInteractiveBorderState.disabled
                : _pressed
                ? CatchInteractiveBorderState.pressed
                : CatchInteractiveBorderState.resting,
          )
        : CatchBorder.resolve(t, CatchBorderRole.boundary, color: border);

    final content = Padding(
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            IconTheme(
              data: IconThemeData(color: foreground, size: CatchIconSize.sm),
              child: leading,
            ),
            const SizedBox(width: CatchSpacing.s2),
          ],
          Flexible(child: Text(label, style: textStyle)),
          if (widget._count case final count?) ...[
            const SizedBox(width: CatchSpacing.micro6),
            Opacity(
              opacity: CatchOpacity.onFillMuted,
              child: Text(
                '$count',
                style: textStyle.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          if (trailing != null) ...[
            const SizedBox(width: CatchSpacing.s2),
            trailing,
          ],
        ],
      ),
    );

    final surface = AnimatedContainer(
      duration: duration,
      curve: CatchMotion.standardCurve,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.enabled && (_pressed || _hovered)
            ? Color.alphaBlend(
                foreground.withValues(
                  alpha: _pressed
                      ? CatchOpacity.controlOverlayPressed
                      : CatchOpacity.controlOverlayHover,
                ),
                background,
              )
            : background,
        borderRadius: radius,
        boxShadow: _focused ? CatchElevation.focusRing(t) : CatchElevation.none,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: semanticBorder.all,
      ),
      child: Padding(
        padding: const EdgeInsets.all(CatchStroke.hairline),
        child: content,
      ),
    );

    final chip = AnimatedScale(
      scale: widget.enabled && _pressed ? _pressedScale : 1,
      duration: duration,
      curve: CatchMotion.standardCurve,
      child: AnimatedOpacity(
        opacity: widget.enabled
            ? CatchOpacity.visible
            : CatchOpacity.disabledControl,
        duration: duration,
        curve: CatchMotion.standardCurve,
        child: surface,
      ),
    );

    final defaultSemanticsLabel = widget._variant == _CatchChipVariant.removable
        ? '${MaterialLocalizations.of(context).deleteButtonTooltip}: $label'
        : label;

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      selected: widget._variant == _CatchChipVariant.selectable
          ? widget.selected
          : null,
      checked: widget._variant == _CatchChipVariant.choice
          ? widget.selected
          : null,
      inMutuallyExclusiveGroup: widget._variant == _CatchChipVariant.choice
          ? widget.mode == CatchChipMode.single
          : null,
      enabled: widget.enabled,
      label:
          widget._semanticsLabel ??
          (widget._count == null
              ? defaultSemanticsLabel
              : '$defaultSemanticsLabel, ${widget._count}'),
      onTap: _onPressed,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          excludeFromSemantics: true,
          onTap: _onPressed,
          onHover: (hovered) => setState(() => _hovered = hovered),
          onHighlightChanged: _setPressed,
          onFocusChange: (focused) {
            if (_focused != focused) setState(() => _focused = focused);
          },
          borderRadius: radius,
          splashFactory: NoSplash.splashFactory,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: CatchPlatformTokens.minimumInteractiveExtent,
              minWidth: CatchPlatformTokens.minimumInteractiveExtent,
            ),
            child: Align(widthFactor: 1, heightFactor: 1, child: chip),
          ),
        ),
      ),
    );
  }
}

const EdgeInsets _smallPadding = EdgeInsets.symmetric(
  horizontal: CatchSpacing.s3,
  vertical: CatchSpacing.micro6,
);

TextStyle _smallLabel(Color color) => CatchTextVariant.labelAction
    .style(CatchWindowSize.compact)
    .copyWith(color: color);

/// The 8 px format dot before the label of a chip, ringed in the ink of the
/// chip when the chip is selected in ink. On a chip filled with the format's
/// own colour the dot would vanish, so [_ChipDot.check] puts a check in the
/// chip's ink there. The check keeps the dot's width and draws past it on both
/// sides, so choosing a chip never moves the ones after it.
class _ChipDot extends StatelessWidget {
  const _ChipDot({required Color this.color, this.ring});

  const _ChipDot.check() : color = null, ring = null;

  /// Null draws the check.
  final Color? color;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final ring = this.ring;
    return SizedBox.square(
      dimension: CatchSpacing.s2,
      child: color == null
          ? OverflowBox(
              maxWidth: CatchIconSize.sm,
              maxHeight: CatchIconSize.sm,
              child: Icon(CatchIcons.check, size: CatchIconSize.sm),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: ring == null
                    ? null
                    : CatchElevation.ring(ring, CatchStroke.emphasis),
              ),
            ),
    );
  }
}
