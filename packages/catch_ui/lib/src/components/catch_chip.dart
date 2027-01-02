import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

enum _CatchChipVariant { selectable, removable, filter }

/// A small round label you tap. It filters a list or picks several things, and
/// does nothing else: R7 in `docs/ui_rules.md` says which control does the
/// rest. Words that only say something are text, or a badge for a status.
///
/// - [CatchChip.selectable] is on or off.
/// - [CatchChip.removable] takes away what it names, with a tap anywhere on it.
/// - [CatchChip.filter] has no on or off and does one thing, such as "Add a
///   tag".
class CatchChip extends StatefulWidget {
  /// A plain action chip with no selected state: "Add a tag", "Short answer".
  const CatchChip.filter({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    Widget? leading,
  }) : this._(
         key: key,
         variant: _CatchChipVariant.filter,
         label: label,
         leading: leading,
         onTap: onPressed,
         enabled: onPressed != null,
       );

  /// On or off. A [count] says how many things it leaves. A [dot] puts an event
  /// format's color before the label; picked, the chip fills with that color
  /// instead of ink, with a check where the dot was. A null [onChanged] locks
  /// the chip as it is.
  const CatchChip.selectable({
    Key? key,
    required String label,
    required bool selected,
    required ValueChanged<bool>? onChanged,
    CatchFormat? dot,
    int? count,
  }) : this._(
         key: key,
         variant: _CatchChipVariant.selectable,
         label: label,
         count: count,
         selected: selected,
         onChanged: onChanged,
         enabled: onChanged != null,
         dot: dot,
       );

  const CatchChip.removable({
    Key? key,
    required String label,
    required VoidCallback? onRemove,
  }) : this._(
         key: key,
         variant: _CatchChipVariant.removable,
         label: label,
         onRemove: onRemove,
         enabled: onRemove != null,
       );

  const CatchChip._({
    super.key,
    required this._variant,
    required this.label,
    this.leading,
    this.selected = false,
    this.enabled = true,
    this._onChanged,
    this.onTap,
    this._onRemove,
    this._dot,
    this._count,
  });

  final _CatchChipVariant _variant;
  final CatchFormat? _dot;
  final int? _count;
  final String label;
  final Widget? leading;
  final bool selected;
  final bool enabled;
  final ValueChanged<bool>? _onChanged;
  final VoidCallback? onTap;
  final VoidCallback? _onRemove;

  @override
  State<CatchChip> createState() => _CatchChipState();
}

class _CatchChipState extends State<CatchChip> with CatchSelectionTick {
  @override
  bool chosenIn(CatchChip widget) => widget.selected;

  static const double _pressedScale = 0.97;

  bool _pressed = false;
  bool _focused = false;
  bool _hovered = false;

  VoidCallback? get _onPressed {
    if (!widget.enabled) return null;
    return switch (widget._variant) {
      _CatchChipVariant.selectable => ticking(
        () => widget._onChanged!(!widget.selected),
      ),
      _CatchChipVariant.filter => widget.onTap,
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

  @override
  Widget build(BuildContext context) {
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

    switch (widget._variant) {
      case _CatchChipVariant.removable:
      case _CatchChipVariant.filter:
        background = t.surface;
        foreground = t.ink;
        border = t.line2;
        leading = widget.leading;
        break;
      case _CatchChipVariant.selectable:
        final dot = widget._dot;
        background = widget.selected ? dot?.accent ?? t.primary : t.surface;
        foreground = widget.selected ? dot?.ink ?? t.primaryInk : t.ink;
        border = widget.selected ? Colors.transparent : t.line2;
        // A selected chip shows by its fill alone, as the system draws it:
        // no tick and no shadow. A chip filled with its format's colour would
        // hide the dot, so a check takes the dot's place.
        leading = dot == null
            ? null
            : _ChipDot(color: widget.selected ? null : dot.accent);
        break;
    }

    final textStyle = CatchTextVariant.labelAction
        .style(CatchRootScope.sizeClassOf(context))
        .copyWith(color: foreground);
    final trailing = widget._variant == _CatchChipVariant.removable
        ? Icon(CatchIcons.close, color: foreground, size: CatchIconSize.sm)
        : null;
    final semanticBorder = _focused
        ? CatchBorder.resolve(t, CatchBorderRole.focus)
        : widget._variant == _CatchChipVariant.selectable && widget.selected
        ? CatchBorder.resolve(
            t,
            CatchBorderRole.selected,
            color: widget._dot?.accent,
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

    // As tall as the buttons of a row of tools, which it stands beside.
    final content = Container(
      constraints: const BoxConstraints(
        minHeight: CatchLayout.chipContentMinHeight,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: CatchButtonTokens.rowPaddingX,
        vertical: CatchSpacing.s1,
      ),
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
        // What was chosen can be read, also where it can't be changed.
        opacity: widget.enabled || widget.selected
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
      enabled: widget.enabled,
      label: widget._count == null
          ? defaultSemanticsLabel
          : '$defaultSemanticsLabel, ${widget._count}',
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

/// The 8 px format dot before the label of a chip. On a chip filled with the
/// format's own color the dot would vanish, so a check in the chip's ink stands
/// there. It keeps the dot's width and draws past it on both sides, so choosing
/// a chip never moves the ones after it.
class _ChipDot extends StatelessWidget {
  const _ChipDot({required this.color});

  /// Null draws the check.
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: CatchSpacing.s2,
    child: color == null
        ? OverflowBox(
            maxWidth: CatchIconSize.sm,
            maxHeight: CatchIconSize.sm,
            child: Icon(CatchIcons.check, size: CatchIconSize.sm),
          )
        : DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
  );
}
