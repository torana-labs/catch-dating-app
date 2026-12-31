import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/components/catch_primary_rail.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:material_ui/material_ui.dart';

/// A segmented control's height: md 40, sm 32.
enum CatchPageTabBarSize {
  md(GeneratedCatchSizeTokens.controlMd),
  sm(GeneratedCatchSizeTokens.controlSm);

  const CatchPageTabBarSize(this.extent);

  final double extent;
}

/// The system Segmented: two to five views of the same thing in a pill
/// track, each with an optional [CatchOption.count]; the selected ink pill
/// slides between equal items, or the items keep their own widths and scroll
/// when [fill] is false. Moving around the app belongs to CatchTabBar.
///
/// It works as the phone's own segmented control does: a tap picks an item, a
/// finger on the filled track carries the pill along and picks where it lets
/// go, and every change ticks. Let go away from the track, nothing changes.
class CatchPageTabBar<T> extends StatelessWidget implements CatchPrimaryRail {
  /// The system Segmented control.
  const CatchPageTabBar.segmented({
    super.key,
    required this.selected,
    required this.options,
    this.onChanged,
    this.size = CatchPageTabBarSize.md,
    this.fill = true,
    this.label,
    this.position,
  }) : assert(options.length > 0),
       assert(
         position == null || fill,
         'Only the sliding pill has a position.',
       );

  /// The committed value; a followed [position] does not change it.
  final T selected;
  final ValueChanged<T>? onChanged;
  final List<CatchOption<T>> options;

  /// The track's height.
  final CatchPageTabBarSize size;

  /// Equal items with a sliding pill (true), or items at
  /// their own widths that scroll.
  final bool fill;

  /// The group's screen-reader label, such as "Show guests".
  final String? label;

  /// With [fill] only: where the pill is between the items, for a
  /// body the finger moves. 0.5 is halfway from the first item to the second.
  /// The pill follows it as it changes, and each label takes its ink from
  /// the part of it the pill covers. [selected] stays the committed value.
  final ValueListenable<double>? position;

  @override
  Size get preferredSize => Size.fromHeight(size.extent);

  @override
  Widget build(BuildContext context) => _CatchSegmentedPill<T>(
    selected: selected,
    options: options,
    onChanged: onChanged,
    size: size,
    fill: fill,
    label: label,
    position: position,
  );
}

class _CatchSegmentedPill<T> extends StatefulWidget {
  const _CatchSegmentedPill({
    required this.selected,
    required this.options,
    required this.onChanged,
    required this.size,
    required this.fill,
    required this.label,
    required this.position,
  });

  final T selected;
  final List<CatchOption<T>> options;
  final ValueChanged<T>? onChanged;
  final CatchPageTabBarSize size;
  final bool fill;
  final String? label;
  final ValueListenable<double>? position;

  @override
  State<_CatchSegmentedPill<T>> createState() => _CatchSegmentedPillState<T>();
}

class _CatchSegmentedPillState<T> extends State<_CatchSegmentedPill<T>> {
  /// The track's inset around the pill.
  static const double _inset = CatchSpacing.micro3;

  /// How near an item a followed position counts as resting on it.
  static const double _settled = 0.001;

  /// The item a finger holds the pill on, and after it lets go the item the
  /// followed position is still on its way to.
  int? _dragged;
  bool _dragging = false;
  bool _ticked = false;

  int get _index => widget.options
      .indexWhere((option) => option.value == widget.selected)
      .clamp(0, widget.options.length - 1);

  @override
  void initState() {
    super.initState();
    widget.position?.addListener(_arrive);
  }

  @override
  void didUpdateWidget(_CatchSegmentedPill<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.position != widget.position) {
      oldWidget.position?.removeListener(_arrive);
      widget.position?.addListener(_arrive);
    }
    final dragged = _dragged;
    if (dragged == null) return;
    if (dragged >= widget.options.length ||
        !widget.fill ||
        widget.onChanged == null) {
      _dragged = null;
      _dragging = false;
    } else if (!_dragging && (widget.position == null || dragged != _index)) {
      _dragged = null;
    }
  }

  @override
  void dispose() {
    widget.position?.removeListener(_arrive);
    super.dispose();
  }

  /// Gives the pill back to the followed position once that has caught up.
  void _arrive() {
    final dragged = _dragged;
    if (_dragging || dragged == null) return;
    if ((widget.position!.value - dragged).abs() < _settled) {
      setState(() => _dragged = null);
    }
  }

  void _drag(int? to) {
    if (to != null && !widget.options[to].enabled) return;
    final from = _dragged ?? _index;
    setState(() {
      _dragging = true;
      _dragged = to ?? _index;
    });
    if (to == null || to == from) return;
    _ticked = true;
    catchSelectionHaptic();
  }

  void _drop() {
    if (!_dragging) return;
    final to = _dragged!;
    final ticked = _ticked;
    _ticked = false;
    if (to == _index) {
      setState(() {
        _dragging = false;
        _dragged = null;
      });
      return;
    }
    setState(() => _dragging = false);
    if (!ticked) catchSelectionHaptic();
    final value = widget.options[to].value;
    widget.onChanged!(value);
    // A caller that keeps its value gets its pill back.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _dragging || _dragged != to) return;
      if (widget.position == null || widget.selected != value) {
        setState(() => _dragged = null);
      }
    });
  }

  void _cancelDrag() {
    if (!_dragging) return;
    setState(() {
      _dragging = false;
      _dragged = null;
      _ticked = false;
    });
  }

  void _pick(CatchOption<T> option) {
    if (option.value != widget.selected) catchSelectionHaptic();
    widget.onChanged!(option.value);
  }

  @override
  Widget build(BuildContext context) {
    final _CatchSegmentedPill(
      :options,
      :selected,
      :onChanged,
      :size,
      :fill,
      :label,
      :position,
    ) = widget;
    final t = CatchTokens.of(context);
    final ground = CatchRootScope.groundOf(context);
    final index = _index;
    final dragged = _dragged;
    // A pill that follows a position moves with it and adds nothing.
    final duration =
        position != null && dragged == null ||
            (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
        ? Duration.zero
        : GeneratedCatchDurationTokens.standard;
    final radius = BorderRadius.circular(CatchRadius.pill);
    // [inked] is the item the pill is on, which a drag moves before the
    // selection.
    Widget item(int at, double? width, {required int inked, bool fit = false}) {
      final option = options[at];
      final on = at == index;
      final count = option.count;
      final color = at == inked ? t.onPrimary : t.ink;
      final body = Padding(
        padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: CatchSpacing.micro6,
          children: [
            Flexible(
              child: CatchText(
                option.label,
                variant: CatchTextVariant.labelAction,
                maxLines: 1,
              ),
            ),
            if (count != null)
              Opacity(
                opacity: _countOpacity,
                child: CatchText(
                  '$count',
                  variant: CatchTextVariant.labelAction,
                  numeric: true,
                ),
              ),
          ],
        ),
      );
      final pressable = option.enabled && onChanged != null;
      final pick = pressable ? () => _pick(option) : null;
      return Semantics(
        role: fill ? SemanticsRole.tab : null,
        selected: on,
        button: true,
        enabled: pressable,
        onTap: pick,
        value: Localizations.of<MaterialLocalizations>(
          context,
          MaterialLocalizations,
        )?.tabLabel(tabIndex: at + 1, tabCount: options.length),
        label: [
          option.semanticLabel ?? option.label,
          ?count?.toString(),
        ].join(' '),
        excludeSemantics: true,
        child: CatchPressSurface(
          onTap: pick,
          shape: const StadiumBorder(),
          excludeFromSemantics: true,
          child: AnimatedDefaultTextStyle(
            duration: duration,
            style: TextStyle(color: color),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: width == null && on ? t.primary : null,
                borderRadius: radius,
              ),
              child: SizedBox(
                width: width,
                child: Center(
                  widthFactor: width == null ? 1 : null,
                  child: fit
                      ? FittedBox(fit: BoxFit.scaleDown, child: body)
                      : body,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final scroller = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var at = 0; at < options.length; at++)
            item(at, null, inked: index),
        ],
      ),
    );
    final track = !fill
        ? scroller
        : LayoutBuilder(
            builder: (context, constraints) {
              // Each item keeps at least its own width and shares the rest
              // equally. When they cannot all fit, as at large text, every
              // item takes an equal share and its label scales down to it,
              // so all of them stay visible instead of scrolling off.
              final natural = [
                for (final option in options) _naturalWidth(context, option),
              ];
              final total = natural.fold<double>(0, (sum, w) => sum + w);
              final fit = total > constraints.maxWidth;
              final share = fit
                  ? 0.0
                  : (constraints.maxWidth - total) / options.length;
              final widths = [
                for (final w in natural)
                  fit ? constraints.maxWidth / options.length : w + share,
              ];
              Widget pillAt(double at) {
                final from = at.floor().clamp(0, options.length - 1);
                final to = at.ceil().clamp(0, options.length - 1);
                final between = at - from;
                double startOf(int item) =>
                    widths.take(item).fold<double>(0, (sum, w) => sum + w);
                final pillStart =
                    startOf(from) + (startOf(to) - startOf(from)) * between;
                final pillWidth =
                    widths[from] + (widths[to] - widths[from]) * between;
                final labels = Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < options.length; i++)
                      item(i, widths[i], inked: at.round(), fit: fit),
                  ],
                );
                return Stack(
                  children: [
                    AnimatedPositionedDirectional(
                      duration: duration,
                      curve: GeneratedCatchEasingTokens.standard,
                      start: pillStart,
                      top: 0,
                      bottom: 0,
                      width: pillWidth,
                      child: DecoratedBox(
                        key: const ValueKey<String>('catch_segmented.pill'),
                        decoration: BoxDecoration(
                          color: t.primary,
                          borderRadius: radius,
                        ),
                      ),
                    ),
                    // Between two items each label takes its ink from the
                    // part of it the pill covers, so neither is ever light
                    // on the track or dark on the pill. At rest the labels
                    // draw as they always have.
                    if (between < _settled || between > 1 - _settled)
                      labels
                    else
                      ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) {
                          final leading = switch (Directionality.of(context)) {
                            TextDirection.ltr => pillStart,
                            TextDirection.rtl =>
                              bounds.width - pillStart - pillWidth,
                          };
                          final from = (leading / bounds.width).clamp(0.0, 1.0);
                          final to = ((leading + pillWidth) / bounds.width)
                              .clamp(0.0, 1.0);
                          return LinearGradient(
                            colors: [
                              t.ink,
                              t.ink,
                              t.onPrimary,
                              t.onPrimary,
                              t.ink,
                              t.ink,
                            ],
                            stops: [0, from, from, to, to, 1],
                          ).createShader(bounds);
                        },
                        child: labels,
                      ),
                  ],
                );
              }

              final pill = position == null || dragged != null
                  ? pillAt((dragged ?? index).toDouble())
                  : ValueListenableBuilder<double>(
                      valueListenable: position,
                      builder: (context, at, _) => pillAt(at),
                    );
              if (onChanged == null) return pill;
              // Null well above or below the track, where letting go changes
              // nothing.
              int? itemAt(Offset finger) {
                final height = constraints.maxHeight;
                if (finger.dy < -height || finger.dy > height * 2) return null;
                var left = switch (Directionality.of(context)) {
                  TextDirection.ltr => finger.dx,
                  TextDirection.rtl => constraints.maxWidth - finger.dx,
                };
                for (var i = 0; i < widths.length - 1; i++) {
                  left -= widths[i];
                  if (left < 0) return i;
                }
                return widths.length - 1;
              }

              return GestureDetector(
                excludeFromSemantics: true,
                dragStartBehavior: DragStartBehavior.down,
                onHorizontalDragStart: (details) =>
                    _drag(itemAt(details.localPosition)),
                onHorizontalDragUpdate: (details) {
                  final to = itemAt(details.localPosition);
                  if ((to ?? index) != _dragged) _drag(to);
                },
                onHorizontalDragEnd: (_) => _drop(),
                onHorizontalDragCancel: _cancelDrag,
                child: pill,
              );
            },
          );
    return Semantics(
      // A tab bar holds nothing but tabs, and a scroller would come between.
      role: fill ? SemanticsRole.tabBar : null,
      container: true,
      explicitChildNodes: true,
      label: label,
      child: SizedBox(
        // At large text the track grows with its labels instead of cutting
        // them; a parent of fixed height still wins.
        height: math.max(size.extent, _labelHeight(context) + _inset * 2),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ground == CatchGround.tile || ground == CatchGround.nested
                ? t.nested
                : t.tile,
            borderRadius: radius,
          ),
          child: Padding(padding: const EdgeInsets.all(_inset), child: track),
        ),
      ),
    );
  }

  /// The height of a label's line at the reader's text size.
  static double _labelHeight(BuildContext context) {
    final style = CatchTextVariant.labelAction.style(
      CatchRootScope.sizeClassOf(context),
    );
    return MediaQuery.textScalerOf(context).scale(style.fontSize ?? 0) *
        (style.height ?? 1);
  }

  /// A count after its label, at 66% of the item's ink.
  static const double _countOpacity = 0.66;

  /// An item's label, count and padding, measured in the label role.
  static double _naturalWidth(
    BuildContext context,
    CatchOption<Object?> option,
  ) {
    final style = CatchTextVariant.labelAction.style(
      CatchRootScope.sizeClassOf(context),
    );
    final scaler = MediaQuery.textScalerOf(context);
    double measure(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final count = option.count;
    return measure(option.label) +
        (count == null ? 0 : CatchSpacing.micro6 + measure('$count')) +
        CatchComponentLayout.pageTabChromeWidth;
  }
}
