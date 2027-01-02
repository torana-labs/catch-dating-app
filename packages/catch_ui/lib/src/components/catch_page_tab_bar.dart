import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/components/catch_page_rail.dart';
import 'package:catch_ui/src/components/catch_primary_rail.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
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

/// How a control that picks one of a few is drawn, by what it does.
///
/// - [CatchPageTabBar.pages]: the pages of one screen, as words with a line
///   under the open one. `CatchViewScreen` draws it, and nothing else does.
/// - [CatchPageTabBar.segmented]: one setting with two to four short values, in
///   a pill track: a period, a list or a map. All its words are one size. Where
///   they don't fit side by side, as at large text, a label takes a second line
///   between its words. Where that would still cut a word, an even number of
///   items stands two to a line, and otherwise one to a line. On a wide window
///   it stops at the reading lane.
///
/// Neither filters a list. Numbers over the list do (`CatchMetricPicker`),
/// else chips, else Filter in the search field. Moving around the app belongs
/// to CatchTabBar.
class CatchPageTabBar<T> extends StatelessWidget implements CatchPrimaryRail {
  /// The pages of one screen: two or more words, each with an optional
  /// [CatchOption.count].
  const CatchPageTabBar.pages({
    super.key,
    required this.selected,
    required this.options,
    this.onChanged,
    this.label,
    this.position,
  }) : assert(options.length > 0),
       _pages = true,
       size = CatchPageTabBarSize.md,
       fill = false;

  /// The system Segmented control: the selected ink pill slides between equal
  /// items, or the items keep their own widths and scroll when [fill] is
  /// false.
  const CatchPageTabBar.segmented({
    super.key,
    required this.selected,
    required this.options,
    this.onChanged,
    this.size = CatchPageTabBarSize.md,
    this.fill = true,
    this.label,
  }) : assert(options.length > 0),
       position = null,
       _pages = false;

  final bool _pages;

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

  /// With [CatchPageTabBar.pages] only: where the line is between the words,
  /// for a body the finger moves. 0.5 is halfway from the first to the second.
  /// The line follows it, and each word takes its ink with it. [selected]
  /// stays the committed value.
  final ValueListenable<double>? position;

  @override
  Size get preferredSize => Size.fromHeight(size.extent);

  @override
  Widget build(BuildContext context) => _pages
      ? CatchPageRail<T>(
          selected: selected as T,
          options: options,
          onChanged: onChanged,
          label: label,
          position: position,
        )
      : _CatchSegmentedPill<T>(
          selected: selected,
          options: options,
          onChanged: onChanged,
          size: size,
          fill: fill,
          label: label,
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
  });

  final T? selected;
  final List<CatchOption<T>> options;
  final ValueChanged<T>? onChanged;
  final CatchPageTabBarSize size;
  final bool fill;
  final String? label;

  /// The track's inset around the pill.
  static const double _inset = CatchSpacing.micro3;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final ground = CatchRootScope.groundOf(context);
    final found = options.indexWhere((option) => option.value == selected);
    final chosen = found >= 0 || selected != null;
    final index = found.clamp(0, options.length - 1);
    final duration = MediaQuery.maybeOf(context)?.disableAnimations ?? false
        ? Duration.zero
        : GeneratedCatchDurationTokens.standard;
    final color = catchGroundFill(t, ground);
    const pill = BorderRadius.all(Radius.circular(CatchRadius.pill));
    Widget item(int at, {bool wraps = false, BorderRadius corners = pill}) {
      final option = options[at];
      final on = chosen && at == index;
      final count = option.count;
      final color = on ? t.onPrimary : t.ink;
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
      final press = onChanged == null
          ? null
          : () {
              if (!on) catchSelectionHaptic();
              onChanged!(option.value);
            };
      return Semantics(
        selected: on,
        button: true,
        enabled: press != null,
        label: [
          option.semanticLabel ?? option.label,
          ?count?.toString(),
        ].join(' '),
        onTap: press,
        container: true,
        child: CatchPressSurface(
          onTap: press,
          shape: RoundedRectangleBorder(borderRadius: corners),
          focusRing: color,
          excludeFromSemantics: true,
          child: ExcludeSemantics(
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
                    for (var at = 0; at < options.length; at++) item(at),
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
          final trackWidth = math.min(
            constraints.maxWidth,
            CatchLayout.maxContentWidth,
          );
          final width = trackWidth - _inset * 2;
          final (:widths, :perLine, :wraps, height: itemHeight) = _arrange(
            context,
            width: width,
            oneLine: oneLine,
          );
          final rows = (options.length / perLine).ceil();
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
              Rect.fromLTWH(
                widths
                    .skip(at - at % perLine)
                    .take(at % perLine)
                    .fold<double>(0, (sum, w) => sum + w),
                extent * (at ~/ perLine),
                widths[at],
                extent,
              ),
          ];
          final thumb = DecoratedBox(
            key: const ValueKey<String>('catch_segmented.pill'),
            decoration: BoxDecoration(
              color: t.primary,
              borderRadius: pillRadius,
            ),
          );

          final track = SizedBox(
            width: trackWidth,
            height: height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: trackRadius,
              ),
              child: Padding(
                padding: const EdgeInsets.all(_inset),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (chosen)
                      AnimatedPositionedDirectional(
                        duration: duration,
                        curve: GeneratedCatchEasingTokens.standard,
                        start: places[index].left,
                        top: places[index].top,
                        width: places[index].width,
                        height: places[index].height,
                        child: thumb,
                      ),
                    for (final (at, place) in places.indexed)
                      PositionedDirectional(
                        start: place.left,
                        top: place.top,
                        width: place.width,
                        height: place.height,
                        child: item(at, wraps: wraps, corners: pillRadius),
                      ),
                  ],
                ),
              ),
            ),
          );
          return trackWidth == constraints.maxWidth
              ? track
              : Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: track,
                );
        },
      ),
    );
  }

  /// How the filled track holds its items in [width]. On one line each keeps
  /// at least its own width and shares the rest equally. Else every item takes
  /// an equal share, its label on two lines at most. Where that would cut a
  /// word or need a third line an even number stands two to a line, so none is
  /// left alone on one, and otherwise they stand one to a line.
  ({List<double> widths, int perLine, bool wraps, double height}) _arrange(
    BuildContext context, {
    required double width,
    required double oneLine,
  }) {
    final count = options.length;
    final natural = [
      for (final option in options)
        _chromeWidth(context, option) + _label(context, option.label).width,
    ];
    final total = natural.fold<double>(0, (sum, w) => sum + w);
    if (total <= width) {
      final share = (width - total) / count;
      return (
        widths: [for (final w in natural) w + share],
        perLine: count,
        wraps: false,
        height: oneLine,
      );
    }
    List<({double height, int lines, bool cutsWord, double width})> labelsIn(
      double itemWidth,
    ) => [
      for (final option in options)
        _label(
          context,
          option.label,
          maxWidth: itemWidth - _chromeWidth(context, option),
        ),
    ];
    bool fits(int perLine) => labelsIn(
      width / perLine,
    ).every((label) => !label.cutsWord && label.lines <= 2);
    final perLine = fits(count)
        ? count
        : count > 2 && count.isEven && fits(2)
        ? 2
        : 1;
    final share = width / perLine;
    return (
      widths: [for (final _ in options) share],
      perLine: perLine,
      wraps: true,
      height: labelsIn(
        share,
      ).map((label) => label.height + CatchSpacing.s2).fold(oneLine, math.max),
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
    )..layout();
    // Read before it wraps: a word already broken no longer reports its width.
    final longestWord = painter.minIntrinsicWidth;
    painter.layout(maxWidth: math.max(0, maxWidth));
    final measured = (
      width: painter.width,
      height: painter.height,
      lines: painter.computeLineMetrics().length,
      cutsWord: longestWord > maxWidth,
    );
    painter.dispose();
    return measured;
  }
}
