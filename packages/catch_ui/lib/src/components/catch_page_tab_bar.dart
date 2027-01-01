import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/components/catch_primary_rail.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/foundation.dart';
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
/// All its words are one size. Where they don't fit side by side, as at large
/// text, a label takes a second line between its words, and where that would
/// still cut a word the items stand one under another at full width.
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

  /// The committed value; a followed [position] does not change it. Null, where
  /// no option has that value, is a question nobody answered yet: no item is
  /// on.
  final T? selected;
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

class _CatchSegmentedPill<T> extends StatelessWidget {
  const _CatchSegmentedPill({
    required this.selected,
    required this.options,
    required this.onChanged,
    required this.size,
    required this.fill,
    required this.label,
    required this.position,
  });

  final T? selected;
  final List<CatchOption<T>> options;
  final ValueChanged<T>? onChanged;
  final CatchPageTabBarSize size;
  final bool fill;
  final String? label;
  final ValueListenable<double>? position;

  /// The track's inset around the pill.
  static const double _inset = CatchSpacing.micro3;

  /// How near an item a followed position counts as resting on it.
  static const double _settled = 0.001;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final ground = CatchRootScope.groundOf(context);
    final found = options.indexWhere((option) => option.value == selected);
    final chosen = found >= 0 || selected != null;
    final index = found.clamp(0, options.length - 1);
    final position = this.position;
    // A pill that follows a position moves with it and adds nothing.
    final duration =
        position != null ||
            (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
        ? Duration.zero
        : GeneratedCatchDurationTokens.standard;
    final color = ground == CatchGround.tile || ground == CatchGround.nested
        ? t.nested
        : t.tile;
    const pill = BorderRadius.all(Radius.circular(CatchRadius.pill));
    // [inked] is the item the pill is on, which a drag moves before the
    // selection.
    Widget item(int at, {required int inked, bool wraps = false}) {
      final option = options[at];
      final on = chosen && at == index;
      final count = option.count;
      final color = chosen && at == inked ? t.onPrimary : t.ink;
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
                align: TextAlign.center,
                maxLines: wraps ? null : 1,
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
      return Semantics(
        selected: on,
        button: true,
        enabled: pressable,
        label: [
          option.semanticLabel ?? option.label,
          ?count?.toString(),
        ].join(' '),
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: pressable ? () => onChanged!(option.value) : null,
          child: AnimatedDefaultTextStyle(
            duration: duration,
            style: TextStyle(color: color),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: !fill && on ? t.primary : null,
                borderRadius: pill,
              ),
              child: Center(widthFactor: fill ? null : 1, child: body),
            ),
          ),
        ),
      );
    }

    final oneLine = math.max(size.extent - _inset * 2, _lineHeight(context));
    if (!fill) {
      return Semantics(
        container: true,
        label: label,
        child: SizedBox(
          // At large text the track grows with its labels instead of cutting
          // them; a parent of fixed height still wins.
          height: oneLine + _inset * 2,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, borderRadius: pill),
            child: Padding(
              padding: const EdgeInsets.all(_inset),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var at = 0; at < options.length; at++)
                      item(at, inked: index),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: label,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth - _inset * 2;
          final (:widths, :stacked, :wraps, height: itemHeight) = _arrange(
            context,
            width: width,
            oneLine: oneLine,
          );
          final rows = stacked ? options.length : 1;
          // A parent of fixed height still wins.
          final height = constraints.constrainHeight(
            itemHeight * rows + _inset * 2,
          );
          final extent = (height - _inset * 2) / rows;
          // A taller track keeps the corners it has at one line.
          final trackRadius = wraps
              ? BorderRadius.circular(size.extent / 2)
              : pill;
          final pillRadius = wraps
              ? BorderRadius.circular(size.extent / 2 - _inset)
              : pill;
          // Each item's place, measured from the reading side.
          final places = [
            for (var at = 0; at < options.length; at++)
              stacked
                  ? Rect.fromLTWH(0, extent * at, width, extent)
                  : Rect.fromLTWH(
                      widths.take(at).fold<double>(0, (sum, w) => sum + w),
                      0,
                      widths[at],
                      extent,
                    ),
          ];

          Widget pillAt(double at) {
            final from = at.floor().clamp(0, options.length - 1);
            final to = at.ceil().clamp(0, options.length - 1);
            final between = at - from;
            final on = Rect.lerp(places[from], places[to], between)!;
            final labels = Stack(
              children: [
                for (final (i, place) in places.indexed)
                  PositionedDirectional(
                    start: place.left,
                    top: place.top,
                    width: place.width,
                    height: place.height,
                    child: item(i, inked: at.round(), wraps: wraps),
                  ),
              ],
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                if (chosen)
                  AnimatedPositionedDirectional(
                    duration: duration,
                    curve: GeneratedCatchEasingTokens.standard,
                    start: on.left,
                    top: on.top,
                    width: on.width,
                    height: on.height,
                    child: DecoratedBox(
                      key: const ValueKey<String>('catch_segmented.pill'),
                      decoration: BoxDecoration(
                        color: t.primary,
                        borderRadius: pillRadius,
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
                      final (leading, covered, whole) = stacked
                          ? (on.top, on.height, bounds.height)
                          : (
                              switch (Directionality.of(context)) {
                                TextDirection.ltr => on.left,
                                TextDirection.rtl => bounds.width - on.right,
                              },
                              on.width,
                              bounds.width,
                            );
                      final from = (leading / whole).clamp(0.0, 1.0);
                      final to = ((leading + covered) / whole).clamp(0.0, 1.0);
                      return LinearGradient(
                        begin: stacked
                            ? Alignment.topCenter
                            : Alignment.centerLeft,
                        end: stacked
                            ? Alignment.bottomCenter
                            : Alignment.centerRight,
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

          return SizedBox(
            width: constraints.maxWidth,
            height: height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: trackRadius,
              ),
              child: Padding(
                padding: const EdgeInsets.all(_inset),
                child: position == null
                    ? pillAt(index.toDouble())
                    : ValueListenableBuilder<double>(
                        valueListenable: position,
                        builder: (context, at, _) => pillAt(at),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// How the filled track holds its items in [width]. On one line each keeps
  /// at least its own width and shares the rest equally. Else every item takes
  /// an equal share, its label on two lines at most, and where that would cut
  /// a word or need a third line they stand one under another.
  ({List<double> widths, bool stacked, bool wraps, double height}) _arrange(
    BuildContext context, {
    required double width,
    required double oneLine,
  }) {
    final natural = [
      for (final option in options)
        _chromeWidth(context, option) + _label(context, option.label).width,
    ];
    final total = natural.fold<double>(0, (sum, w) => sum + w);
    if (total <= width) {
      final share = (width - total) / options.length;
      return (
        widths: [for (final w in natural) w + share],
        stacked: false,
        wraps: false,
        height: oneLine,
      );
    }
    double tallest(double itemWidth) => options
        .map(
          (option) =>
              _label(
                context,
                option.label,
                maxWidth: itemWidth - _chromeWidth(context, option),
              ).height +
              CatchSpacing.s2,
        )
        .fold(oneLine, math.max);
    final share = width / options.length;
    final stacked = options.any((option) {
      final label = _label(
        context,
        option.label,
        maxWidth: share - _chromeWidth(context, option),
      );
      return label.cutsWord || label.lines > 2;
    });
    return (
      widths: [for (final _ in options) stacked ? width : share],
      stacked: stacked,
      wraps: true,
      height: tallest(stacked ? width : share),
    );
  }

  /// The height of a label's line at the reader's text size.
  static double _lineHeight(BuildContext context) {
    final style = CatchTextVariant.labelAction.style(
      CatchRootScope.sizeClassOf(context),
    );
    return MediaQuery.textScalerOf(context).scale(style.fontSize ?? 0) *
        (style.height ?? 1);
  }

  /// A count after its label, at 66% of the item's ink.
  static const double _countOpacity = 0.66;

  /// What an item needs beside its label: its padding and its count.
  static double _chromeWidth(
    BuildContext context,
    CatchOption<Object?> option,
  ) {
    final count = option.count;
    return CatchComponentLayout.pageTabChromeWidth +
        (count == null
            ? 0
            : CatchSpacing.micro6 + _label(context, '$count').width);
  }

  /// A text measured in the label role at the reader's text size.
  static ({double width, double height, int lines, bool cutsWord}) _label(
    BuildContext context,
    String text, {
    double maxWidth = double.infinity,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: CatchTextVariant.labelAction.style(
          CatchRootScope.sizeClassOf(context),
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout(maxWidth: math.max(0, maxWidth));
    final measured = (
      width: painter.width,
      height: painter.height,
      lines: painter.computeLineMetrics().length,
      cutsWord: painter.minIntrinsicWidth > maxWidth,
    );
    painter.dispose();
    return measured;
  }
}
