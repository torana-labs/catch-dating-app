// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_top_bar_capsule_surface.dart';
import 'package:catch_ui/src/components/catch_top_bar_parts.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// One way a bar's labelled actions can show: which are labels, whether those
/// take a second line, and the main one drawn as its icon instead.
typedef CatchTopBarFit = ({
  CatchTopBarAction? glyph,
  List<CatchTopBarAction> labels,
  bool wrap,
});

/// The end of a top bar: its actions in their capsules, and how wide a row with
/// them is, for each way they can show.
///
/// The icons and the first label share a capsule; a second label has its own,
/// so two labels never read as one.
class CatchTopBarTrailing {
  CatchTopBarTrailing({
    required this.context,
    required this.leadItems,
    required this.live,
    required this.actions,
    required this.quiet,
    required this.main,
    required this.iconOnly,
    required this.yields,
  });

  final BuildContext context;

  /// What stands before the actions: a search field, the live badge.
  final List<Widget> leadItems;
  final String? live;
  final List<Widget> actions;

  /// The quieter labelled action, and the main one after it.
  final CatchTopBarAction? quiet;
  final CatchTopBarAction? main;

  /// Whether the main action is always its icon.
  final bool iconOnly;

  /// Whether the actions give way to the title when both do not fit.
  final bool yields;

  late final CatchTokens _tokens = CatchTokens.of(context);
  late final CatchWindowSize _sizeClass = CatchRootScope.sizeClassOf(context);
  late final TextStyle _labelStyle = CatchTextVariant.labelAction.style(
    _sizeClass,
  );

  /// The ways the labelled actions can show, widest first.
  late final List<CatchTopBarFit> fits = () {
    final fallback = main?.icon == null ? null : main;
    return <CatchTopBarFit>[
      (
        glyph: iconOnly ? main : null,
        labels: [?quiet, if (!iconOnly) ?main],
        wrap: false,
      ),
      if (yields) ...[
        if (fallback != null && !iconOnly)
          (glyph: fallback, labels: [?quiet], wrap: false),
        if (quiet != null || main != null && fallback == null)
          (
            glyph: fallback,
            labels: [?quiet, if (fallback == null) ?main],
            wrap: true,
          ),
      ],
    ];
  }();

  /// The first of [fits] with an icon in place of a label, else the widest: a
  /// title folds only after that.
  late final int glyphFit = math.max(
    0,
    fits.indexWhere((fit) => fit.glyph != null),
  );

  /// The items of the row for each of [fits].
  late final List<List<Widget>> rows = [for (final fit in fits) _items(fit)];

  /// How wide [text] is on one line in [variant].
  double textWidth(String text, CatchTextVariant variant) {
    final painter = _painterOf(text, variant)..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  /// How many lines [text] takes in [variant] where it may be [width] wide; a
  /// width too small for its longest word is no room at all.
  int linesOf(String text, CatchTextVariant variant, double width) {
    final painter = _painterOf(text, variant)
      ..layout(maxWidth: math.max(0, width));
    final lines = painter.minIntrinsicWidth > width
        ? text.length
        : painter.computeLineMetrics().length;
    painter.dispose();
    return lines;
  }

  /// Whether [title] takes at most two lines in [width], and the small [around]
  /// lines above and under it at most [most] each.
  bool foldsIn(
    double width,
    String title,
    CatchTextVariant variant,
    List<(String?, CatchTextVariant)> around, {
    required int most,
  }) =>
      linesOf(title, variant, width) <= 2 &&
      around.every(
        (line) => line.$1 == null || linesOf(line.$1!, line.$2, width) <= most,
      );

  TextPainter _painterOf(String text, CatchTextVariant variant) => TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(
        variant.style(_sizeClass, register: CatchRootScope.registerOf(context)),
      ),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  );

  /// How wide the whole row is with [fit] beside a title that takes [title]
  /// with whatever holds it.
  double rowExtent(
    CatchTopBarFit fit, {
    required double title,
    required bool leading,
  }) {
    final live = this.live;
    final icons = _iconsOf(fit);
    return CatchTopBarTokens.compactRowExtent(
      title: title,
      leading: leading,
      pieces: [
        if (live != null) CatchBadge.liveWidthOf(context, live),
        if (icons > 0 || fit.labels.isNotEmpty)
          CatchTopBarTokens.controlExtent * icons +
              (fit.labels.isEmpty ? 0 : _labelExtent(fit, 0)),
        if (fit.labels.length > 1) _labelExtent(fit, 1),
      ],
    );
  }

  int _iconsOf(CatchTopBarFit fit) =>
      actions.length + (fit.glyph == null ? 0 : 1);

  double _labelExtent(CatchTopBarFit fit, int index) {
    final action = fit.labels[index];
    return CatchTopBarTokens.labelExtent(
      _labelTextWidth(action.label, wrap: fit.wrap) +
          (action.picks
              ? CatchTopBarTokens.chevronGap + CatchTopBarTokens.chevronSize
              : 0),
      afterGlyph: index == 0 && _iconsOf(fit) > 0,
    );
  }

  // The narrowest box that holds the label in one line, or in two.
  double _labelTextWidth(String label, {required bool wrap}) {
    final words = label.split(' ');
    return [
      if (!wrap || words.length == 1)
        textWidth(label, CatchTextVariant.labelAction)
      else
        for (var at = 1; at < words.length; at++)
          math.max(
            textWidth(words.take(at).join(' '), CatchTextVariant.labelAction),
            textWidth(words.skip(at).join(' '), CatchTextVariant.labelAction),
          ),
    ].reduce(math.min);
  }

  List<Widget> _items(CatchTopBarFit fit) {
    final glyph = fit.glyph;
    final labels = [
      for (final (index, action) in fit.labels.indexed)
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: fit.wrap ? _labelExtent(fit, index) : double.infinity,
          ),
          child: CatchButton.text(
            key: action.key,
            label: action.label,
            onPressed: action.onPressed,
            status: action.status,
            semanticsLabel: action.semanticsLabel,
            foregroundColor: _tokens.ink,
            trailing: action.picks
                ? CatchIcon(
                    CatchIcons.expand,
                    size: CatchTopBarTokens.chevronSize,
                  )
                : null,
            leadingGap: CatchTopBarTokens.chevronGap,
            shape: const StadiumBorder(),
            textStyle: _labelStyle,
            minimumSize: const Size.square(CatchTopBarTokens.controlExtent),
            padding: EdgeInsetsDirectional.only(
              start: index == 0 && _iconsOf(fit) > 0
                  ? CatchTopBarTokens.labelPaddingAfterGlyph
                  : CatchTopBarTokens.labelPadding,
              end: CatchTopBarTokens.labelPadding,
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
    ];
    final shared = [
      ...actions,
      if (glyph != null)
        CatchIconAction.toolbar(
          key: glyph.key,
          icon: glyph.icon!,
          tooltip: glyph.semanticsLabel ?? glyph.label,
          onPressed: glyph.status == CatchButtonStatus.idle
              ? glyph.onPressed
              : null,
        ),
      ...labels.take(1),
    ];
    return [
      ...leadItems,
      if (shared.isNotEmpty)
        CatchTopBarCapsuleSurface(
          child: Row(mainAxisSize: MainAxisSize.min, children: shared),
        ),
      for (final label in labels.skip(1))
        CatchTopBarCapsuleSurface(child: label),
    ];
  }
}
