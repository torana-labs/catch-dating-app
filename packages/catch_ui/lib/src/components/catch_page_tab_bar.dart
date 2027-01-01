import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/components/catch_page_rail.dart';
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

/// How a control that picks one of a few is drawn, by what it does.
///
/// - [CatchPageTabBar.pages]: the pages of one screen, as words with a line
///   under the open one. `CatchViewScreen` draws it, and nothing else does.
/// - [CatchPageTabBar.segmented]: one setting with two to four short values, in
///   a pill track: a period, a list or a map.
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
          selected: selected,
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

  final T selected;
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
    final index = options
        .indexWhere((option) => option.value == selected)
        .clamp(0, options.length - 1);
    final duration = MediaQuery.maybeOf(context)?.disableAnimations ?? false
        ? Duration.zero
        : GeneratedCatchDurationTokens.standard;
    final radius = BorderRadius.circular(CatchRadius.pill);
    Widget item(int at, double? width, {bool fit = false}) {
      final option = options[at];
      final on = at == index;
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
      final press = option.enabled && onChanged != null
          ? () => onChanged!(option.value)
          : null;
      return Semantics(
        selected: on,
        button: true,
        enabled: press != null,
        label: [
          option.semanticLabel ?? option.label,
          ?count?.toString(),
        ].join(' '),
        onTap: press,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: press,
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
        children: [for (var at = 0; at < options.length; at++) item(at, null)],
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
              return Stack(
                children: [
                  AnimatedPositionedDirectional(
                    duration: duration,
                    curve: GeneratedCatchEasingTokens.standard,
                    start: widths
                        .take(index)
                        .fold<double>(0, (sum, width) => sum + width),
                    top: 0,
                    bottom: 0,
                    width: widths[index],
                    child: DecoratedBox(
                      key: const ValueKey<String>('catch_segmented.pill'),
                      decoration: BoxDecoration(
                        color: t.primary,
                        borderRadius: radius,
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < options.length; i++)
                        item(i, widths[i], fit: fit),
                    ],
                  ),
                ],
              );
            },
          );
    return Semantics(
      container: true,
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
