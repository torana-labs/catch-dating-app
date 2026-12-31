// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_top_bar_capsule_surface.dart';
import 'package:catch_ui/src/components/catch_top_bar_parts.dart';
import 'package:catch_ui/src/components/catch_top_bar_scope.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// One way a bar's text actions can show: which are labels, whether those take
/// a second line, and the button drawn as its icon instead.
typedef CatchTopBarFit = ({
  CatchTopBarButton? glyph,
  List<CatchTopBarButton> labels,
  bool wrap,
});

/// The end of a top bar: what its actions look like, and how wide a row with
/// them is, for each way they can show.
class CatchTopBarTrailing {
  CatchTopBarTrailing({
    required this.context,
    required this.leadItems,
    required this.live,
    required this.actions,
    required this.quiet,
    required this.button,
    required this.iconOnly,
    required this.yields,
    required this.grouped,
    required this.floating,
  });

  final BuildContext context;

  /// What stands before the actions: a search field, the live badge.
  final List<Widget> leadItems;
  final String? live;
  final List<Widget> actions;

  /// The quiet text action, and the main one after it.
  final CatchTopBarButton? quiet;
  final CatchTopBarButton? button;

  /// Whether the main action is always its icon.
  final bool iconOnly;

  /// Whether the actions give way to the title when both do not fit.
  final bool yields;

  /// Whether the small actions share one capsule and the main one is solid.
  final bool grouped;

  /// Whether they float over the page, at the size of its other pieces.
  final bool floating;

  late final CatchTokens _tokens = CatchTokens.of(context);
  late final CatchWindowSize _sizeClass = CatchRootScope.sizeClassOf(context);
  late final TextStyle _labelStyle = CatchTextVariant.labelAction.style(
    _sizeClass,
  );

  double get _pieceExtent => floating
      ? CatchTopBarTokens.floatingExtent
      : CatchTopBarTokens.glyphControlExtent;

  /// The ways the text actions can show, widest first.
  late final List<CatchTopBarFit> fits = () {
    final fallback = button?.icon == null ? null : button;
    return <CatchTopBarFit>[
      (
        glyph: iconOnly ? button : null,
        labels: [?quiet, if (!iconOnly) ?button],
        wrap: false,
      ),
      if (yields) ...[
        if (fallback != null && !iconOnly)
          (glyph: fallback, labels: [?quiet], wrap: false),
        if (quiet != null || button != null && fallback == null)
          (
            glyph: fallback,
            labels: [?quiet, if (fallback == null) ?button],
            wrap: true,
          ),
      ],
    ];
  }();

  /// The items of the row for each of [fits].
  late final List<List<Widget>> rows = [
    for (final fit in fits) grouped ? _groupedItems(fit) : _bareItems(fit),
  ];

  /// How wide [text] is on one line in [variant].
  double textWidth(String text, CatchTextVariant variant) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(
          variant.style(
            _sizeClass,
            register: CatchRootScope.registerOf(context),
          ),
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  /// How wide the whole row is with [fit] beside a title of [titleWidth].
  double rowExtent(
    CatchTopBarFit fit, {
    required double titleWidth,
    required bool leading,
    required bool avatar,
  }) {
    final quiet = this.quiet;
    final live = this.live;
    final main = fit.glyph == null ? button : null;
    return grouped
        ? CatchTopBarTokens.groupedRowExtent(
            title: !floating
                ? titleWidth
                : titleWidth +
                      CatchTopBarTokens.floatingPadding * 2 +
                      (avatar ? CatchTopBarTokens.floatingExtent : 0),
            leading: leading,
            glyphs: actions.length,
            others: [if (live != null) CatchBadge.liveWidthOf(context, live)],
            grouped: [
              if (quiet != null)
                CatchTopBarTokens.pillExtent(
                  _labelTextWidth(quiet.label, wrap: fit.wrap),
                ),
            ],
            main: fit.glyph != null
                ? CatchIconAction.targetExtentFor(_pieceExtent)
                : main == null
                ? null
                : CatchTopBarTokens.pillExtent(
                    _labelTextWidth(main.label, wrap: fit.wrap),
                  ),
          )
        : CatchTopBarTokens.compactRowExtent(
            title: titleWidth,
            leading: leading,
            glyphs: actions.length + (fit.glyph == null ? 0 : 1),
            others: [
              if (live != null) CatchBadge.liveWidthOf(context, live),
              for (final text in fit.labels)
                _labelWidth(text.label, wrap: fit.wrap),
            ],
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

  double _labelWidth(String label, {required bool wrap}) =>
      CatchTopBarTokens.textActionExtent(_labelTextWidth(label, wrap: wrap));

  // The small actions in one capsule, then the main one, solid.
  List<Widget> _groupedItems(CatchTopBarFit fit) {
    final glyph = fit.glyph;
    final quiet = this.quiet;
    final main = glyph == null ? button : null;
    // Their labels: the quiet one bare in the capsule, the main one solid.
    final [quietPill, mainPill] = [
      for (final (text, solid) in [(quiet, false), (main, true)])
        text == null
            ? null
            : ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: fit.wrap
                      ? CatchTopBarTokens.pillExtent(
                          _labelTextWidth(text.label, wrap: true),
                        )
                      : double.infinity,
                ),
                child: CatchButton.text(
                  key: text.key,
                  label: text.label,
                  onPressed: text.onPressed,
                  status: text.status,
                  foregroundColor: solid ? _tokens.primaryInk : _tokens.ink,
                  backgroundColor: solid ? _tokens.primary : null,
                  disabledForegroundColor: solid ? _tokens.ink2 : null,
                  disabledBackgroundColor: solid ? _tokens.track : null,
                  shape: const StadiumBorder(),
                  textStyle: _labelStyle,
                  minimumSize: Size.square(_pieceExtent),
                  padding: const EdgeInsets.symmetric(
                    horizontal: CatchTopBarTokens.floatingPadding,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
    ];
    return [
      ...leadItems,
      if (actions.isNotEmpty || quietPill != null)
        CatchTopBarCapsuleSurface(
          extent: _pieceExtent,
          child: CatchTopBarScope(
            tone: CatchTopBarTone.glass,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [...actions, ?quietPill],
            ),
          ),
        ),
      if (glyph != null)
        CatchIconAction(
          key: glyph.key,
          tooltip: glyph.label,
          size: _pieceExtent,
          borderRadius: CatchTopBarTokens.mediaControlRadius,
          variant: CatchIconActionVariant.plain,
          backgroundColor: glyph.onPressed == null
              ? _tokens.track
              : _tokens.primary,
          onPressed: _whenIdle(glyph),
          child: Icon(
            glyph.icon,
            size: CatchTopBarTokens.glyphSize,
            color: glyph.onPressed == null ? _tokens.ink2 : _tokens.primaryInk,
          ),
        ),
      ?mainPill,
    ];
  }

  // Bare glyphs, then ink labels.
  List<Widget> _bareItems(CatchTopBarFit fit) {
    final glyph = fit.glyph;
    return [
      ...leadItems,
      if (glyph != null)
        CatchIconAction.toolbar(
          key: glyph.key,
          icon: glyph.icon!,
          tooltip: glyph.label,
          onPressed: _whenIdle(glyph),
        ),
      ...actions,
      // All of the side padding is on the title's side, so the last label ends
      // on the page's content edge and the target keeps its width.
      for (final text in fit.labels)
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: fit.wrap
                ? _labelWidth(text.label, wrap: true)
                : double.infinity,
          ),
          child: CatchButton.text(
            key: text.key,
            label: text.label,
            onPressed: text.onPressed,
            status: text.status,
            foregroundColor: _tokens.ink,
            textStyle: _labelStyle,
            padding: const EdgeInsetsDirectional.only(
              start: CatchTopBarTokens.textActionPaddingStart,
            ),
            alignment: AlignmentDirectional.centerEnd,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
    ];
  }

  static VoidCallback? _whenIdle(CatchTopBarButton button) =>
      button.status == CatchButtonStatus.idle ? button.onPressed : null;
}
