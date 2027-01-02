// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';

/// What `CatchPageTabBar.pages` draws: each page's name, the open one in full
/// ink over a line. Names that do not fit scroll, with the open one in sight.
class CatchPageRail<T> extends StatefulWidget {
  const CatchPageRail({
    super.key,
    required this.selected,
    required this.options,
    required this.onChanged,
    required this.label,
    required this.position,
  });

  final T selected;
  final List<CatchOption<T>> options;
  final ValueChanged<T>? onChanged;
  final String? label;
  final ValueListenable<double>? position;

  @override
  State<CatchPageRail<T>> createState() => _CatchPageRailState<T>();
}

class _CatchPageRailState<T> extends State<CatchPageRail<T>> {
  static const _variant = CatchTextVariant.titleRow;
  static const double _gap = CatchSpacing.s6;
  static const double _countGap = CatchSpacing.micro6;
  static const double _line = CatchStroke.selected;

  final _scroll = ScrollController();

  /// Where the open name was last brought into sight for, so a page the reader
  /// scrolls by hand stays where they left it.
  (int, double)? _shown;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int get _index => widget.options
      .indexWhere((option) => option.value == widget.selected)
      .clamp(0, widget.options.length - 1);

  void _show(double start, double width) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final target = (start + width / 2 - position.viewportDimension / 2).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 1) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(target);
    } else {
      position.animateTo(
        target,
        duration: GeneratedCatchDurationTokens.standard,
        curve: GeneratedCatchEasingTokens.standard,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final options = widget.options;
    final index = _index;
    double widthOf(String text) => CatchText.lineWidth(context, text, _variant);
    final widths = [
      for (final option in options)
        widthOf(option.label) +
            (option.count == null ? 0 : _countGap + widthOf('${option.count}')),
    ];
    final starts = <double>[_gap / 2];
    for (final width in widths) {
      starts.add(starts.last + width + _gap);
    }
    final shown = (index, widths.fold<double>(0, (sum, width) => sum + width));
    if (_shown != shown) {
      _shown = shown;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _show(starts[index], widths[index]),
      );
    }

    VoidCallback? tapOf(CatchOption<T> option) => widget.onChanged != null
        ? () {
            if (option.value != widget.selected) catchSelectionHaptic();
            widget.onChanged!(option.value);
          }
        : null;
    final position = widget.position;
    // A line that follows a finger moves with it and adds nothing.
    final duration = position != null || MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : GeneratedCatchDurationTokens.standard;
    return Semantics(
      container: true,
      label: widget.label,
      child: SizedBox(
        height: heightOf(context),
        // The first name stands on the page's edge, and its focus ring and
        // pressed shape reach past it as they do past every other name.
        child: LayoutBuilder(
          builder: (context, constraints) => Transform.translate(
            offset: Offset(
              Directionality.of(context) == TextDirection.ltr
                  ? -_gap / 2
                  : _gap / 2,
              0,
            ),
            child: OverflowBox(
              alignment: AlignmentDirectional.centerStart,
              maxWidth: constraints.maxWidth + _gap / 2,
              fit: OverflowBoxFit.deferToChild,
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                child: ValueListenableBuilder<double>(
                  valueListenable:
                      position ?? AlwaysStoppedAnimation(index.toDouble()),
                  builder: (context, at, _) {
                    final from = at.floor().clamp(0, options.length - 1);
                    final to = at.ceil().clamp(0, options.length - 1);
                    final between = at - from;
                    double blend(List<double> values) =>
                        values[from] + (values[to] - values[from]) * between;
                    return Stack(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (i, option) in options.indexed)
                              Semantics(
                                selected: i == index,
                                button: true,
                                enabled: tapOf(option) != null,
                                label: [
                                  option.semanticLabel ?? option.label,
                                  ?option.count?.toString(),
                                ].join(' '),
                                onTap: tapOf(option),
                                container: true,
                                child: CatchPressSurface(
                                  onTap: tapOf(option),
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(CatchRadius.button),
                                    ),
                                  ),
                                  focusRing: t.ink,
                                  excludeFromSemantics: true,
                                  // The room between two names belongs to both.
                                  child: ExcludeSemantics(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: _gap / 2,
                                      ),
                                      child: Container(
                                        width: widths[i],
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: AnimatedDefaultTextStyle(
                                          duration: duration,
                                          style: TextStyle(
                                            color: Color.lerp(
                                              t.ink2,
                                              t.ink,
                                              (1 - (at - i).abs()).clamp(0, 1),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            spacing: _countGap,
                                            children: [
                                              CatchText(
                                                option.label,
                                                variant: _variant,
                                                maxLines: 1,
                                              ),
                                              if (option.count
                                                  case final count?)
                                                CatchText(
                                                  '$count',
                                                  variant: _variant,
                                                  tone: CatchTextTone.secondary,
                                                  maxLines: 1,
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        AnimatedPositionedDirectional(
                          key: const ValueKey<String>('catch_page_rail.line'),
                          duration: duration,
                          curve: GeneratedCatchEasingTokens.standard,
                          start: blend(starts),
                          width: blend(widths),
                          bottom: 0,
                          height: _line,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: t.ink,
                              borderRadius: BorderRadius.circular(_line),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A control's height; at large text it grows with the names.
  static double heightOf(BuildContext context) {
    final style = _variant.style(
      CatchRootScope.sizeClassOf(context),
      register: CatchRootScope.registerOf(context),
    );
    return math.max(
      GeneratedCatchSizeTokens.controlMd,
      MediaQuery.textScalerOf(context).scale(style.fontSize ?? 0) *
              (style.height ?? 1) +
          CatchSpacing.s4,
    );
  }
}
