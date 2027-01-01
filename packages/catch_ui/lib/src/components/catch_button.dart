import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button_content_row.dart';
import 'package:catch_ui/src/components/catch_count_badge.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_line_width.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

part 'catch_button_kinds.dart';
part 'catch_button_specs.dart';

/// Canonical labelled action with command, row, text and floating recipes.
///
/// The default recipe owns CTA hierarchy, density, busy status and geometry.
/// Named recipes keep toolbar and counted floating behavior
/// explicit while preserving one labelled-action owner. A label is never drawn
/// smaller than its text style: a long one takes a second line, and buttons
/// side by side in a [CatchStack] row stack when one label would.
///
/// [CatchStack]: CatchStack
class CatchButton extends StatefulWidget implements CatchLineWidth {
  const CatchButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = CatchButtonVariant.primary,
    this.size = CatchButtonSize.lg,
    this.mode = CatchButtonMode.pill,
    this.leading,
    this.trailing,
    this.status = CatchButtonStatus.idle,
    this.fullWidth = false,
    this.isInteractive = true,
    this.semanticsLabel,
    this.accentColor,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
  }) : _text = false,
       tone = CatchButtonTone.primary,
       disabledForegroundColor = null,
       disabledBackgroundColor = null,
       side = null,
       shape = null,
       textStyle = null,
       leadingGap = CatchSpacing.micro6,
       focusNode = null,
       tapTargetSize = null,
       minimumSize = const Size.square(CatchSpacing.s10),
       padding = const EdgeInsets.symmetric(horizontal: CatchSpacing.s2),
       alignment = Alignment.center,
       _command = false,
       _row = false,
       _chosen = null,
       _faceHeight = null,
       _floatingIcon = null,
       value = null,
       count = null;

  /// Full-width sheet action whose hierarchy follows its declared purpose.
  const CatchButton.sheet({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    required CatchButtonEmphasis role,
    Widget? leading,
    CatchButtonStatus status = CatchButtonStatus.idle,
  }) : this(
         key: key,
         label: label,
         onPressed: onPressed,
         variant: role == CatchButtonEmphasis.commit
             ? CatchButtonVariant.primary
             : CatchButtonVariant.secondary,
         fullWidth: true,
         leading: leading,
         status: status,
       );

  /// Unboxed toolbar command with natural-height text and optional edge media.
  const CatchButton.command({
    super.key,
    required this.label,
    required this.onPressed,
    this.leading,
    this.trailing,
    this.semanticsLabel,
  }) : _text = false,
       tone = CatchButtonTone.primary,
       disabledForegroundColor = null,
       disabledBackgroundColor = null,
       side = null,
       shape = null,
       textStyle = null,
       leadingGap = CatchSpacing.micro6,
       focusNode = null,
       tapTargetSize = null,
       minimumSize = const Size.square(CatchSpacing.s10),
       padding = const EdgeInsets.symmetric(horizontal: CatchSpacing.s2),
       alignment = Alignment.center,
       _command = true,
       _row = false,
       _chosen = null,
       _faceHeight = null,
       _floatingIcon = null,
       value = null,
       count = null,
       variant = CatchButtonVariant.quiet,
       size = CatchButtonSize.lg,
       mode = CatchButtonMode.rounded,
       status = CatchButtonStatus.idle,
       fullWidth = false,
       isInteractive = true,
       accentColor = null,
       backgroundColor = null,
       foregroundColor = null,
       borderColor = null;

  /// The button a list row ends in, and the one under an in-page notice: a
  /// filled 36 px face, no outline. Only `CatchIndexRow` and `CatchNotice`
  /// build one, from the action a screen hands them.
  const CatchButton.row({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    String? semanticsLabel,
    CatchButtonStatus status = CatchButtonStatus.idle,
  }) : this._inRow(
         key: key,
         label: label,
         onPressed: onPressed,
         semanticsLabel: semanticsLabel,
         status: status,
       );

  /// One answer of a `CatchAnswerInput`: the row button's face, filled with ink
  /// while it is the given answer. It fills the width it gets.
  const CatchButton.answer({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    required bool chosen,
    double faceHeight = CatchButtonTokens.rowHeight,
  }) : this._inRow(
         key: key,
         label: label,
         onPressed: onPressed,
         chosen: chosen,
         faceHeight: faceHeight,
         fullWidth: true,
       );

  const CatchButton._inRow({
    super.key,
    required this.label,
    required this.onPressed,
    this.semanticsLabel,
    this.status = CatchButtonStatus.idle,
    this._chosen,
    this._faceHeight,
    this.fullWidth = false,
  }) : _text = false,
       _command = false,
       _row = true,
       _floatingIcon = null,
       tone = CatchButtonTone.neutral,
       disabledForegroundColor = null,
       disabledBackgroundColor = null,
       side = null,
       shape = null,
       textStyle = null,
       leadingGap = CatchSpacing.micro6,
       focusNode = null,
       tapTargetSize = null,
       minimumSize = const Size.square(CatchSpacing.s10),
       padding = const EdgeInsets.symmetric(horizontal: CatchSpacing.s2),
       alignment = Alignment.center,
       leading = null,
       trailing = null,
       value = null,
       count = null,
       variant = CatchButtonVariant.quiet,
       size = CatchButtonSize.sm,
       mode = CatchButtonMode.rounded,
       isInteractive = true,
       accentColor = null,
       backgroundColor = null,
       foregroundColor = null,
       borderColor = null;

  /// Floating action with optional value text and a typed count badge: a
  /// pill with a soft shadow and no outline, the labelled partner of
  /// [CatchIconActionVariant.float].
  CatchButton.floating({
    super.key,
    IconData? icon,
    required this.label,
    this.value,
    int count = 0,
    required VoidCallback this.onPressed,
    this.semanticsLabel,
  }) : assert(label.trim().isNotEmpty, 'label must not be empty'),
       assert(count >= 0, 'count must not be negative'),
       assert(
         semanticsLabel == null || semanticsLabel.trim().isNotEmpty,
         'semanticsLabel must not be empty when provided',
       ),
       count = count,
       _floatingIcon = icon,
       _text = false,
       tone = CatchButtonTone.primary,
       disabledForegroundColor = null,
       disabledBackgroundColor = null,
       side = null,
       shape = null,
       textStyle = null,
       leadingGap = CatchSpacing.micro6,
       focusNode = null,
       tapTargetSize = null,
       minimumSize = const Size.square(CatchSpacing.s10),
       padding = const EdgeInsets.symmetric(horizontal: CatchSpacing.s2),
       alignment = Alignment.center,
       _command = false,
       _row = false,
       _chosen = null,
       _faceHeight = null,
       leading = null,
       trailing = null,
       variant = CatchButtonVariant.secondary,
       size = CatchButtonSize.lg,
       mode = CatchButtonMode.pill,
       status = CatchButtonStatus.idle,
       fullWidth = false,
       isInteractive = true,
       accentColor = null,
       backgroundColor = null,
       foregroundColor = null,
       borderColor = null;

  /// Inline or dialog action with native text-button feedback and focus.
  const CatchButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = CatchButtonTone.primary,
    this.foregroundColor,
    this.backgroundColor,
    this.disabledForegroundColor,
    this.disabledBackgroundColor,
    this.side,
    this.shape,
    this.textStyle,
    this.leading,
    this.trailing,
    this.leadingGap = CatchSpacing.micro6,
    this.focusNode,
    this.tapTargetSize,
    this.minimumSize = const Size.square(CatchSpacing.s10),
    this.padding = const EdgeInsets.symmetric(horizontal: CatchSpacing.s2),
    this.alignment = Alignment.center,
    this.status = CatchButtonStatus.idle,
    this.semanticsLabel,
  }) : _text = true,
       _command = false,
       _row = false,
       _chosen = null,
       _faceHeight = null,
       _floatingIcon = null,
       value = null,
       count = null,
       variant = CatchButtonVariant.quiet,
       size = CatchButtonSize.lg,
       mode = CatchButtonMode.rounded,
       fullWidth = false,
       isInteractive = true,
       accentColor = null,
       borderColor = null;

  final bool _text;
  final bool _command;
  final bool _row;

  /// Whether this is the given answer; null on every button but
  /// [CatchButton.answer].
  final bool? _chosen;
  final double? _faceHeight;
  final IconData? _floatingIcon;

  /// The clear part of a row button's tap target above and below its face, at
  /// the reader's text size, for a label on one line. What holds the button
  /// takes this off its own space, so the face sits where the page's rhythm
  /// puts it. Larger text fills the target and leaves none.
  static double rowTargetSlackOf(BuildContext context) {
    const spec = _ButtonSizeSpec.row;
    final label = _textSize(context, ' ', spec.textStyle(context));
    final face = math.max(spec.height, label.height + spec.paddingY * 2);
    return math.max(
      0,
      (CatchPlatformTokens.minimumInteractiveExtent - face) / 2,
    );
  }

  /// Unbroken label width of a text-only action; dialog action reflow uses it.
  static double minimumLabelWidth(
    BuildContext context,
    String label, {
    CatchButtonSize size = CatchButtonSize.lg,
  }) {
    final spec = _ButtonSizeSpec.from(size);
    return math.max(
      CatchPlatformTokens.minimumInteractiveExtent,
      _textWidth(context, label, spec.textStyle(context)) + spec.padding * 2,
    );
  }

  static double _textWidth(
    BuildContext context,
    String text,
    TextStyle style,
  ) => _textSize(context, text, style).width.ceilToDouble();

  /// The size of [text] on one line at the reader's text size.
  static Size _textSize(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final size = painter.size;
    painter.dispose();
    return size;
  }

  _ButtonSizeSpec get _spec =>
      _row ? _ButtonSizeSpec.row : _ButtonSizeSpec.from(size);

  /// What stays clear on each side of the label. A button that fills its width
  /// centers its label, so only a long one comes this near the edge; an answer
  /// has its width from the others, so a long one may come nearer still.
  double get _leastPadding => _chosen != null
      ? CatchSpacing.s2
      : fullWidth
      ? math.min(_spec.padding, CatchButtonTokens.leastPaddingX)
      : _spec.padding;

  /// This button's width with its icons and its label on one line.
  @override
  double lineWidthOf(BuildContext context) =>
      _lineWidth(context, _spec.padding);

  @override
  double leastLineWidthOf(BuildContext context) =>
      _lineWidth(context, _leastPadding);

  double _lineWidth(BuildContext context, double side) {
    final (style, sides, gap) = _text
        ? (
            textStyle ?? CatchTextStyles.titleS(context),
            padding.resolve(Directionality.of(context)).horizontal,
            leadingGap,
          )
        : _command
        ? (CatchTextStyles.control(context), 0.0, CatchSpacing.s2)
        : (_spec.textStyle(context), side * 2, CatchSpacing.micro6);
    final icons = [
      for (final icon in [?leading, ?trailing])
        gap +
            switch (icon) {
              CatchIcon(:final size) || Icon(:final size?) => size,
              _ => CatchIconSize.md,
            },
    ];
    return math.max(
      CatchPlatformTokens.minimumInteractiveExtent,
      icons.fold(_textWidth(context, label, style) + sides, (a, b) => a + b),
    );
  }

  final String label;
  final VoidCallback? onPressed;
  final CatchButtonVariant variant;
  final CatchButtonSize size;
  final CatchButtonMode mode;
  final CatchButtonStatus status;
  final Widget? leading;
  final Widget? trailing;
  @override
  final bool fullWidth;
  final bool isInteractive;
  final String? semanticsLabel;

  /// Floating recipe's secondary text, preserving caller casing and wrapping.
  final String? value;

  /// Floating count; zero hides the badge, while other recipes carry no count.
  final int? count;

  final CatchButtonTone tone;
  final Color? disabledForegroundColor;
  final Color? disabledBackgroundColor;
  final BorderSide? side;
  final OutlinedBorder? shape;
  final TextStyle? textStyle;
  final double leadingGap;
  final FocusNode? focusNode;
  final MaterialTapTargetSize? tapTargetSize;
  final Size minimumSize;
  final EdgeInsetsGeometry padding;

  /// Where a text action's label sits in a target wider than it: a label that
  /// must meet an edge of its parent sits at that edge.
  final AlignmentGeometry alignment;

  bool get isLoading => status == CatchButtonStatus.loading;

  /// Activity pigment for a primary button, paired to white unless overridden.
  final Color? accentColor;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;

  @override
  State<CatchButton> createState() => _CatchButtonState();
}

class _CatchButtonState extends State<CatchButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled =>
      widget.isInteractive && widget.onPressed != null && !widget.isLoading;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    if (widget._text) {
      final color =
          widget.foregroundColor ??
          switch (widget.tone) {
            CatchButtonTone.primary => t.primary,
            CatchButtonTone.neutral => t.ink2,
            CatchButtonTone.danger => t.danger,
          };
      final effectiveDisabledColor = widget.disabledForegroundColor ?? t.ink3;
      final effectiveColor = widget.onPressed == null && !widget.isLoading
          ? effectiveDisabledColor
          : color;
      final effectiveTextStyle =
          widget.textStyle ?? CatchTextStyles.titleS(context);
      final labelText = Text(
        widget.label,
        semanticsLabel: widget.semanticsLabel,
        // A label held to its parent's end wraps toward that edge.
        textAlign: widget.alignment == AlignmentDirectional.centerEnd
            ? TextAlign.end
            : TextAlign.center,
        style: effectiveTextStyle.copyWith(color: effectiveColor),
      );

      return TextButton(
        onPressed: widget.isLoading ? null : widget.onPressed,
        focusNode: widget.focusNode,
        style:
            TextButton.styleFrom(
              foregroundColor: color,
              backgroundColor: widget.backgroundColor,
              disabledForegroundColor: effectiveDisabledColor,
              disabledBackgroundColor: widget.disabledBackgroundColor,
              minimumSize: Size(
                math.max(
                  widget.minimumSize.width,
                  CatchPlatformTokens.minimumInteractiveExtent,
                ),
                math.max(
                  widget.minimumSize.height,
                  CatchPlatformTokens.minimumInteractiveExtent,
                ),
              ),
              // Compact density must not subtract pixels from the platform floor.
              visualDensity: VisualDensity.standard,
              padding: widget.padding,
              alignment: widget.alignment,
              tapTargetSize: widget.tapTargetSize,
              side: widget.side,
              shape:
                  widget.shape ??
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      CatchButtonTokens.radius,
                    ),
                  ),
              textStyle: effectiveTextStyle,
            ).copyWith(
              overlayColor: WidgetStateProperty<Color?>.fromMap({
                WidgetState.pressed: color.withValues(
                  alpha: CatchOpacity.controlOverlayPressed,
                ),
                WidgetState.hovered | WidgetState.focused: color.withValues(
                  alpha: CatchOpacity.controlOverlayHover,
                ),
              }),
            ),
        child: widget.isLoading
            // The spinner stands in the label's place and color, no fill.
            ? Semantics(
                label: widget.label,
                child: CatchButtonContentRow(
                  label: widget.label,
                  color: effectiveColor,
                  leading: widget.leading,
                  gap: widget.leadingGap,
                  textStyle: effectiveTextStyle,
                  mode: CatchButtonContentRowMode.loading,
                ),
              )
            : widget.leading == null && widget.trailing == null
            ? labelText
            : Row(
                mainAxisSize: MainAxisSize.min,
                spacing: widget.leadingGap,
                children: [
                  ?widget.leading,
                  Flexible(child: labelText),
                  ?widget.trailing,
                ],
              ),
      );
    }
    if (widget.count != null) {
      final icon = widget._floatingIcon;
      final label = widget.label;
      final value = widget.value;
      final count = widget.count!;
      final content = LayoutBuilder(
        builder: (context, constraints) {
          final hasValue = value != null && value.isNotEmpty;
          // Beside a value both keep to one line; the label gives way first.
          final style = CatchTextStyles.control(context, color: t.ink);
          final labelText = Text(
            label,
            maxLines: hasValue ? 1 : null,
            overflow: hasValue ? TextOverflow.ellipsis : null,
            style: style,
          );
          return ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: CatchPlatformTokens.minimumInteractiveExtent,
              minWidth: CatchPlatformTokens.minimumInteractiveExtent,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null)
                  Icon(icon, size: CatchLayout.countPillIconSize, color: t.ink),
                if (icon != null) gapW8,
                Flexible(child: labelText),
                if (hasValue) ...[
                  gapW6,
                  Text(
                    '·',
                    style: CatchTextStyles.buttonSm(context, color: t.ink3),
                  ),
                  gapW6,
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth / 2,
                    ),
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );

      final pill = CatchPaintSurface(
        radius: CatchRadius.pill,
        boxShadow: CatchElevation.iconButtonFloat,
        backgroundColor: t.floatingPillFill,
        borderRole: _focused ? CatchBorderRole.focus : null,
        padding: EdgeInsets.only(
          left: CatchSpacing.s4,
          right: count > 0
              ? CatchCountBadge.labelWidth(context, count) + CatchSpacing.s1
              : CatchSpacing.s4,
        ),
        onTap: widget.onPressed,
        onFocusChange: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        child: content,
      );

      final countedPill = CatchCountBadge(
        count: count,
        offset: const Offset(CatchSpacing.s1, -CatchSpacing.s1),
        child: pill,
      );

      if (widget.semanticsLabel == null) return countedPill;
      return Semantics(
        container: true,
        button: true,
        enabled: true,
        label: widget.semanticsLabel,
        excludeSemantics: true,
        onTap: widget.onPressed,
        child: countedPill,
      );
    }
    if (widget._command) {
      return Semantics(
        button: true,
        enabled: _enabled,
        label: widget.semanticsLabel,
        child: CatchRowPressSurface(
          onTap: _enabled ? widget.onPressed : null,
          expandToMaxWidth: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: CatchPlatformTokens.minimumInteractiveExtent,
              minWidth: CatchPlatformTokens.minimumInteractiveExtent,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: CatchSpacing.s2),
              child: IconTheme(
                data: IconThemeData(
                  size: CatchIconSize.sm,
                  color: _enabled ? t.ink : t.ink3,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.leading != null) ...[
                      widget.leading!,
                      const SizedBox(width: CatchSpacing.s2),
                    ],
                    Flexible(
                      child: Text(
                        widget.label,
                        // Commands own a complete function style. Inheriting
                        // a packaged header style would namespace its system
                        // font as a nonexistent catch_ui font asset.
                        style: CatchTextStyles.control(
                          context,
                          color: _enabled ? t.ink : t.ink3,
                        ).copyWith(inherit: false),
                      ),
                    ),
                    if (widget.trailing != null) ...[
                      const SizedBox(width: CatchSpacing.s2),
                      widget.trailing!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final spec = widget._spec;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final transitionDuration = reduceMotion
        ? CatchMotion.none
        : CatchMotion.fast;
    const radius = CatchButtonTokens.radius;
    var palette = _ButtonPalette.from(widget.variant, t);
    final accent = widget.accentColor;
    if (accent != null && widget.variant == CatchButtonVariant.primary) {
      palette = palette.copyWith(
        background: accent,
        foreground: CatchTokens.editorialWhite,
        border: Colors.transparent,
      );
    }
    final ground = CatchRootScope.groundOf(context);
    final filledSecondary =
        widget.variant == CatchButtonVariant.secondary &&
        (ground == CatchGround.tile ||
            ground == CatchGround.colour ||
            ground == CatchGround.nightTile);
    if (filledSecondary) palette = palette.secondaryOn(ground, t);
    if (widget._row) palette = _ButtonPalette.row(ground, t);
    final chosen = widget._chosen ?? false;
    if (chosen) palette = _ButtonPalette.from(CatchButtonVariant.primary, t);
    palette = palette.copyWith(
      background: widget.backgroundColor,
      foreground: widget.foregroundColor,
      border: widget.borderColor,
    );
    final outlined =
        widget.variant == CatchButtonVariant.secondary && !filledSecondary;
    final engaged = _enabled && (_hovered || _pressed);
    // Outlines share the control border and turn full ink while engaged.
    final border = CatchBorder.resolve(
      t,
      outlined ? CatchBorderRole.control : CatchBorderRole.boundary,
      color: outlined && engaged && widget.borderColor == null
          ? t.ink
          : palette.border,
    );
    final overlayAlpha = _pressed
        ? CatchButtonTokens.pressedAlpha
        : palette.background.a > 0
        ? CatchButtonTokens.hoverFilledAlpha
        : CatchButtonTokens.hoverOutlineAlpha;

    final contentRow = CatchButtonContentRow(
      label: widget.label,
      color: palette.foreground,
      leading: widget.leading,
      trailing: widget.trailing,
      gap: CatchSpacing.micro6,
      fullWidth: widget.fullWidth,
      textStyle: spec.textStyle(context),
      mode: widget.isLoading
          ? CatchButtonContentRowMode.loading
          : CatchButtonContentRowMode.label,
    );

    final buttonContent = Stack(
      alignment: Alignment.center,
      children: [
        // Feedback tints in the label colour, so it reads on every fill.
        if (engaged)
          Positioned.fill(
            child: ColoredBox(
              color: palette.foreground.withValues(alpha: overlayAlpha),
            ),
          ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: widget._leastPadding,
            vertical: spec.paddingY,
          ),
          child: AnimatedSwitcher(
            duration: transitionDuration,
            switchInCurve: CatchMotion.standardCurve,
            switchOutCurve: CatchMotion.standardCurve,
            child: contentRow,
          ),
        ),
      ],
    );

    const ringInset = -CatchButtonTokens.focusRingOutset;
    final decoratedButton = Stack(
      clipBehavior: Clip.none,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: widget._faceHeight ?? spec.height,
          ),
          child: DecoratedBox(
            key: const ValueKey('catch_button.face'),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(radius),
              border: border.all,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: buttonContent,
            ),
          ),
        ),
        // The focus ring sits outside the button, so focus never moves layout.
        if (_focused)
          Positioned(
            left: ringInset,
            top: ringInset,
            right: ringInset,
            bottom: ringInset,
            child: IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey('catch_button.focus_ring'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius - ringInset),
                  border: Border.all(
                    color: t.ink,
                    width: CatchButtonTokens.focusRingWidth,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    final child = AnimatedScale(
      scale: _enabled && _pressed && !reduceMotion
          ? CatchButtonTokens.pressedScale
          : 1,
      duration: transitionDuration,
      curve: CatchMotion.standardCurve,
      child: AnimatedOpacity(
        // The given answer stays clear once it can't change.
        opacity: widget.isInteractive && !_enabled && !chosen
            ? CatchButtonTokens.disabledOpacity
            : 1,
        duration: transitionDuration,
        curve: CatchMotion.standardCurve,
        child: decoratedButton,
      ),
    );

    return Semantics(
      button: widget.isInteractive,
      enabled: widget.isInteractive ? _enabled : null,
      label: widget.semanticsLabel ?? widget.label,
      child: widget.isInteractive
          ? Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _enabled ? widget.onPressed : null,
                onHover: (hovered) => setState(() => _hovered = hovered),
                onFocusChange: (focused) => setState(() => _focused = focused),
                onHighlightChanged: (pressed) =>
                    setState(() => _pressed = pressed),
                // Feedback is painted on the visual button, not its invisible
                // target padding. There is only one gesture/focus owner.
                splashFactory: NoSplash.splashFactory,
                highlightColor: Colors.transparent,
                hoverColor: Colors.transparent,
                focusColor: Colors.transparent,
                borderRadius: BorderRadius.circular(radius),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: CatchPlatformTokens.minimumInteractiveExtent,
                    minWidth: CatchPlatformTokens.minimumInteractiveExtent,
                  ),
                  child: Align(
                    widthFactor: widget.fullWidth ? null : 1,
                    heightFactor: 1,
                    child: widget.fullWidth
                        ? SizedBox(width: double.infinity, child: child)
                        : child,
                  ),
                ),
              ),
            )
          : widget.fullWidth
          ? SizedBox(width: double.infinity, child: child)
          : child,
    );
  }
}
