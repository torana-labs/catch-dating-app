import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_search_field.dart';
import 'package:catch_ui/src/components/catch_top_bar_collapse.dart';
import 'package:catch_ui/src/components/catch_top_bar_scope.dart';
import 'package:catch_ui/src/components/catch_top_bar_search.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/patterns/catch_screen_collapse.dart';
import 'package:catch_ui/src/patterns/catch_workspace_back_scope.dart';
import 'package:catch_ui/src/patterns/catch_workspace_header_layout.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:catch_ui/src/primitives/catch_wordmark.dart';
import 'package:material_ui/material_ui.dart';

/// The six app tops, by depth and surface. `tabHome` is a tab's own screen
/// (nothing at its start), `tool` a pushed screen with back, `subject` a
/// pushed screen over a hero, `step` a step in a flow (with its meter),
/// `live` the night console (with its badge) and `moment` a full-screen
/// moment with close only. The system's `site` header is web-only.
enum CatchTopBarVariant { tabHome, tool, subject, step, live, moment }

/// Back (or close) at the start of a top bar.
@immutable
class CatchTopBarBack {
  const CatchTopBarBack({this.label, this.onPressed, this.close = false});

  /// The tooltip and screen-reader label; null uses the platform's back or
  /// close label.
  final String? label;

  /// Null pops the nearest navigator.
  final VoidCallback? onPressed;

  /// Draws close instead of back (a moment, a sheet-like flow).
  final bool close;
}

/// The one text action at the end of a top bar: "Reset", "Preview", "Save".
@immutable
class CatchTopBarAction {
  const CatchTopBarAction({required this.label, this.onPressed});

  final String label;

  /// Null disables the action.
  final VoidCallback? onPressed;
}

/// The one main action of a top bar, such as "New event" or "Save changes".
/// The bar draws it as plain ink text, never a filled or outlined button, so
/// the title stays the heaviest thing in the bar. The screen picks only its
/// label, status and how it shows on a compact row.
@immutable
class CatchTopBarButton {
  const CatchTopBarButton({
    this.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.status = CatchButtonStatus.idle,
    this.compact = CatchTopBarButtonMode.button,
  }) : assert(
         compact != CatchTopBarButtonMode.icon || icon != null,
         'A button that always shows as a glyph on a compact row needs one.',
       );

  final Key? key;
  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// The glyph a compact row draws in place of the label, never beside it:
  /// always in [CatchTopBarButtonMode.icon], otherwise only when the label
  /// and the bar's title do not both fit. Without one the label stays and may
  /// take a second line.
  final IconData? icon;
  final CatchButtonStatus status;

  /// How the bar shows the button on a compact row. A bar whose title would
  /// be cut asks for [CatchTopBarButtonMode.icon]; the label becomes the
  /// icon's tooltip and screen-reader label.
  final CatchTopBarButtonMode compact;
}

/// How a [CatchTopBarButton] shows on a compact top bar row.
enum CatchTopBarButtonMode {
  /// The label, as text, while it fits beside the title.
  button,

  /// The bar's toolbar glyph, with the label as its tooltip and semantics.
  icon,
}

/// Where a step top bar is in its flow.
@immutable
class CatchTopBarStep {
  const CatchTopBarStep({
    required this.index,
    required this.total,
    required this.label,
  }) : assert(total > 0 && index >= 1 && index <= total);

  /// One-based position of the current step.
  final int index;
  final int total;

  /// The caller's localized position, such as "Step 2 of 5": the context
  /// line, the wide breadcrumb and the meter's screen-reader label.
  final String label;
}

/// The top of every screen.
///
/// Every bar has one title role (`titleTopBar`), on a tab's own screen and a
/// pushed one, on phones and the wide row alike. On a phone page that scrolls
/// under its bar the title starts at [CatchTopBarTokens.largeTitleSize] on the
/// same line and shrinks to the role's own size as the page scrolls; where the
/// page has a title card, the bar's title waits for the card's to go under it.
/// `CatchScreen` decides which, never the caller. Otherwise what changes is
/// depth and surface, never the type:
///
/// * Depth. A `tabHome` bar is a tab's root and has nothing at its start; a
///   pushed bar (`tool`, `subject`, `step`, `live`) starts with back; a
///   covering one starts with close ([CatchTopBarBack.close]); a `moment` is
///   a covering bar with no title. Back and close are bare glyphs on the
///   left, as toolbar actions are at the end ([CatchTopBarScope]).
/// * Surface. A `subject` bar floats over its hero, transparent with its
///   controls on translucent circles, until the page's heading has scrolled
///   under it; a bar the page scrolls under is clear at the top of the page and
///   a see-through strip of its ground after; every other bar sits on the
///   ground and shows its hairline once the body scrolls.
/// * Add-ons. The [kicker] names the record a pushed screen belongs to (an
///   event, form or program, never the organizer) above the title; [status]
///   reads under it; [step] adds the position and a segmented meter; [live]
///   leads the trailing items with the live badge; [navigation] holds a
///   screen's view switcher under the titles.
///
/// On medium and expanded windows every bar but a moment is one 56 px row:
/// the kicker or step becomes a muted breadcrumb before the title and the
/// status follows it. A `tabHome` bar on an expanded window starts its
/// trailing items with the fixed [search] field; otherwise a top bar holds no
/// search or footer, which belong to the body.
///
/// On a phone the title gives way last. When it and the text actions do not
/// fit on one line, measured at the reader's text size, the [button] shows
/// its glyph; then any label left takes a second line; only then is the title
/// shortened.
class CatchTopBar extends StatelessWidget {
  const CatchTopBar({
    super.key,
    required this.variant,
    this.title,
    this.subBrand,
    this.kicker,
    this.status,
    this.back,
    this.action,
    this.button,
    this.actions = const <Widget>[],
    this.step,
    this.live,
    this.search,
    this.navigation,
  }) : assert(
         kicker == null ||
             (variant != CatchTopBarVariant.tabHome &&
                 variant != CatchTopBarVariant.moment),
         "A tab's own bar and a moment take no kicker: the title is the tab, "
         'and the context line names the record a pushed screen belongs to.',
       );

  final CatchTopBarVariant variant;
  final String? title;

  /// A product line after the [title], such as "Host": the title is then the
  /// brand's wordmark ([CatchWordmark]), with the sub-brand after it in
  /// lowercase deep coral on the same line.
  final String? subBrand;

  /// The context line above a pushed bar's title: the event, form or program
  /// the screen belongs to. A breadcrumb before the title on the wide row.
  final String? kicker;

  /// The status line under the title, such as "Started 7:02 · 38 checked
  /// in". After the title on the wide row.
  final String? status;
  final CatchTopBarBack? back;
  final CatchTopBarAction? action;

  /// The screen's main action, last in the bar, drawn as text like [action].
  final CatchTopBarButton? button;

  /// Toolbar glyphs and menus, before the text actions. A labelled action goes
  /// in [button] or [action], and a fact about the screen in [status]: the
  /// bar counts each of these as one glyph when it makes room for the title.
  final List<Widget> actions;

  /// `step` only: the position, the meter and the breadcrumb.
  final CatchTopBarStep? step;

  /// The live badge, such as "Live · 9:04 PM".
  final String? live;

  /// `tabHome` on expanded windows: a search field before the actions,
  /// 240 to 360 px wide.
  final CatchTopBarSearch? search;

  /// Below the titles: the switcher between a screen's views, which stays
  /// with the header while the body scrolls. The hairline paints under it.
  final Widget? navigation;

  /// The window size a bar takes its shape from. In a workspace that is the
  /// window's, not its pane's: a narrow list pane or the sidebar beside a wide
  /// one still draws the one 56 px row, so every pane title sits on one
  /// baseline.
  static CatchWindowSize shapeOf(BuildContext context) =>
      CatchWorkspaceHeaderLayout.contains(context)
      ? CatchWindowSize.fromWidth(MediaQuery.sizeOf(context).width)
      : CatchRootScope.sizeClassOf(context);

  @override
  Widget build(BuildContext context) {
    assert(
      !actions.any((action) => action is CatchBadge),
      'A badge in a top bar takes the room its title needs: use `status`.',
    );
    final tokens = CatchTokens.of(context);
    final sizeClass = CatchRootScope.sizeClassOf(context);
    final scrolled = CatchScreenScope.scrolledOf(context);
    final safeTop = MediaQuery.paddingOf(context).top;
    final gutter = switch (sizeClass) {
      CatchWindowSize.compact => GeneratedCatchLayoutTokens.gutterCompact,
      CatchWindowSize.medium => GeneratedCatchLayoutTokens.gutterMedium,
      CatchWindowSize.expanded => GeneratedCatchLayoutTokens.gutterExpanded,
    };
    final moment = variant == CatchTopBarVariant.moment;
    final wide = shapeOf(context) != CatchWindowSize.compact && !moment;
    // How the title moves on a page that scrolls under this bar; null for a
    // bar that keeps its own place.
    final scope = CatchScreenCollapseScope.maybeOf(context);
    final collapse = (scope?.overBody ?? false) ? scope!.collapse : null;
    final card = collapse == null ? null : scope?.card;
    // A subject bar floats over its hero until the page's heading reaches it.
    final titled = CatchScreenScope.maybeOf(context)?.titled ?? false;
    final overMedia = variant == CatchTopBarVariant.subject && !titled;
    final tone = overMedia ? CatchTopBarTone.media : CatchTopBarTone.solid;
    final step = this.step;
    assert(
      card == null || this.status == null,
      "A title card's `badge` and `line` say what a bar's status would.",
    );
    // A title card already shows the context line, and gives the small bar the
    // one fact it keeps.
    final contextLine = moment || card != null ? null : step?.label ?? kicker;
    final status = moment ? null : card?.summary ?? this.status;

    // Leading: back or close, a bare glyph on the ground and a translucent
    // circle over media. A tab's own bar has none.
    final back = this.back;
    final localizations = MaterialLocalizations.of(context);
    final close = (back?.close ?? false) || moment;
    final leading = back == null
        ? null
        : CatchIconAction(
            tooltip:
                back.label ??
                (close
                    ? localizations.closeButtonTooltip
                    : localizations.backButtonTooltip),
            // A workspace pane goes back through its scope, not the Navigator.
            onPressed:
                back.onPressed ??
                CatchWorkspaceBackScope.maybeOf(context) ??
                () => Navigator.of(context).maybePop(),
            variant: overMedia
                ? CatchIconActionVariant.float
                : CatchIconActionVariant.plain,
            size: overMedia
                ? CatchTopBarTokens.mediaControlExtent
                : CatchTopBarTokens.glyphControlExtent,
            borderRadius: overMedia
                ? CatchTopBarTokens.mediaControlRadius
                : null,
            child: Icon(
              close ? CatchIcons.close : CatchIcons.back,
              size: CatchTopBarTokens.glyphSize,
            ),
          );
    // A bare glyph's square reaches into the gutter, so the glyph itself
    // lines up with the body's edge.
    final leadingInset = leading == null || overMedia
        ? 0.0
        : CatchTopBarTokens.leadingOpticalInset;

    final subBrand = this.subBrand;
    // A moment is close alone: it draws no titles.
    final title = moment ? null : this.title;

    // Trailing: search, the live badge, the glyphs, then the text actions
    // last, in that order.
    final search =
        variant == CatchTopBarVariant.tabHome &&
            sizeClass == CatchWindowSize.expanded
        ? this.search
        : null;
    final action = this.action;
    final button = this.button;
    final buttonGlyph = wide || button?.compact != CatchTopBarButtonMode.icon
        ? null
        : button;
    final live = this.live;
    final leadItems = <Widget>[
      if (search != null)
        SizedBox(
          width:
              (MediaQuery.sizeOf(context).width *
                      CatchTopBarTokens.searchWidthRatio)
                  .clamp(
                    GeneratedCatchLayoutTokens.sidebar,
                    GeneratedCatchLayoutTokens.paneList,
                  ),
          // The bar's field rests open at the bar's own control height, not
          // a list field's.
          child: CatchSearchField.expanding(
            key: search.fieldKey,
            copy: search.copy,
            value: search.value,
            contract: search.contract,
            contractExemption: search.contractExemption,
            placeholder: search.placeholder,
            onChanged: search.onChanged,
            autofocus: search.autofocus,
            enabled: search.enabled,
            textInputAction: search.textInputAction,
            onSubmitted: search.onSubmitted,
            onFocusChanged: search.onFocusChanged,
            semanticLabel: search.semanticLabel ?? search.placeholder,
          ),
        ),
      if (live != null) CatchBadge.live(label: live),
    ];
    // The ways the text actions can show, widest first. Only a phone row
    // beside a typed title has more than one: the brand's wordmark shrinks to
    // fit instead.
    final quiet = action == null
        ? null
        : CatchTopBarButton(label: action.label, onPressed: action.onPressed);
    final fallback = button?.icon == null ? null : button;
    final fits =
        <
          ({
            CatchTopBarButton? glyph,
            List<CatchTopBarButton> labels,
            bool wrap,
          })
        >[
          (
            glyph: buttonGlyph,
            labels: [?quiet, if (buttonGlyph == null) ?button],
            wrap: false,
          ),
          if (!wide && title != null && subBrand == null) ...[
            if (fallback != null && buttonGlyph == null)
              (glyph: fallback, labels: [?quiet], wrap: false),
            if (quiet != null || button != null && fallback == null)
              (
                glyph: fallback,
                labels: [?quiet, if (fallback == null) ?button],
                wrap: true,
              ),
          ],
        ];
    double textWidth(String text, CatchTextVariant variant) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(
            variant.style(
              sizeClass,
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

    // The narrowest box that holds the label in one line, or in two.
    double labelWidth(String label, {required bool wrap}) {
      final words = label.split(' ');
      return CatchTopBarTokens.textActionExtent(
        [
          if (!wrap || words.length == 1)
            textWidth(label, CatchTextVariant.labelAction)
          else
            for (var at = 1; at < words.length; at++)
              math.max(
                textWidth(
                  words.take(at).join(' '),
                  CatchTextVariant.labelAction,
                ),
                textWidth(
                  words.skip(at).join(' '),
                  CatchTextVariant.labelAction,
                ),
              ),
        ].reduce(math.min),
      );
    }

    final trailingRows = [
      for (final (:glyph, :labels, :wrap) in fits)
        [
          ...leadItems,
          if (glyph != null)
            CatchIconAction.toolbar(
              key: glyph.key,
              icon: glyph.icon!,
              tooltip: glyph.label,
              onPressed: glyph.status == CatchButtonStatus.idle
                  ? glyph.onPressed
                  : null,
            ),
          ...actions,
          // All of the side padding is on the title's side, so the last label
          // ends on the page's content edge and the target keeps its width.
          for (final text in labels)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: wrap
                    ? labelWidth(text.label, wrap: true)
                    : double.infinity,
              ),
              child: CatchButton.text(
                key: text.key,
                label: text.label,
                onPressed: text.onPressed,
                status: text.status,
                foregroundColor: tokens.ink,
                textStyle: CatchTextVariant.labelAction.style(sizeClass),
                padding: const EdgeInsetsDirectional.only(
                  start: CatchTopBarTokens.textActionPaddingStart,
                ),
                alignment: AlignmentDirectional.centerEnd,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
        ],
    ];

    // Under enlarged text a pushed title may take a second line and the bar
    // grows to fit it. A tab's own title and the live console keep one, as does
    // a bar over a title card, which already shows the title whole.
    final titleWraps =
        card == null &&
        (variant == CatchTopBarVariant.tool ||
            variant == CatchTopBarVariant.subject) &&
        MediaQuery.textScalerOf(context).scale(1) >=
            CatchTopBarTokens.titleWrapTextScale;
    Widget? titleText = title == null
        ? null
        : Semantics(
            header: true,
            // With a sub-brand the title is the brand wordmark, drawn rather
            // than typed: one line that never wraps, the sub-brand in coral.
            child: subBrand == null
                ? CatchText(
                    title,
                    variant: CatchTextVariant.titleTopBar,
                    maxLines: titleWraps ? 2 : 1,
                    fitWords: titleWraps,
                  )
                : CatchWordmark(
                    label: title,
                    subBrand: subBrand,
                    fontSize:
                        CatchTextVariant.displaySm.style(sizeClass).fontSize ??
                        CatchWordmark.defaultFontSize,
                  ),
          );
    if (titleText != null && collapse != null && subBrand == null) {
      // Enlarged text already makes the title large, so it grows less.
      titleText = CatchTopBarLargeTitle(
        collapse: collapse,
        largeScale: math.max(
          1,
          CatchTopBarTokens.largeTitleSize /
              (MediaQuery.textScalerOf(
                context,
              ).scale(CatchTextVariant.titleTopBar.style(sizeClass).fontSize!)),
        ),
        child: titleText,
      );
    }
    Widget? contextText = contextLine == null
        ? null
        : CatchText(
            contextLine,
            variant: CatchTextVariant.labelTopBarContext,
            tone: CatchTextTone.secondary,
            maxLines: 1,
          );
    Widget? statusText = status == null
        ? null
        : CatchText(
            status,
            variant: CatchTextVariant.bodyTopBarStatus,
            tone: CatchTextTone.secondary,
            maxLines: 1,
          );

    if (collapse != null) {
      if (contextText != null) {
        contextText = CatchTopBarTitleNeighbor(
          collapse: collapse,
          away: -CatchTopBarTokens.largeTitleClearance,
          child: contextText,
        );
      }
      if (statusText != null) {
        statusText = CatchTopBarTitleNeighbor(
          collapse: collapse,
          away: CatchTopBarTokens.largeTitleClearance,
          child: statusText,
        );
      }
    }

    Widget titles;
    if (wide) {
      // The wide row stands its title line on a one-line bar title's
      // baseline, centred in the row, so titles in neighbouring panes and the
      // sidebar's brand share one line. The breadcrumb gives way first.
      double? rowHeight;
      double? rowBaseline;
      if (!titleWraps) {
        final painter = TextPainter(
          text: TextSpan(
            text: title ?? '',
            style: DefaultTextStyle.of(context).style
                .merge(CatchTextVariant.titleTopBar.style(sizeClass))
                .copyWith(leadingDistribution: TextLeadingDistribution.even),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        rowHeight = math.max(CatchTopBarTokens.wideRowHeight, painter.height);
        rowBaseline =
            (rowHeight - painter.height) / 2 +
            painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
        painter.dispose();
      }
      titles = LayoutBuilder(
        builder: (context, constraints) {
          final row = Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: CatchTopBarTokens.breadcrumbGap,
            children: [
              if (contextText != null) ...[
                Flexible(child: contextText),
                const ExcludeSemantics(
                  child: CatchText(
                    '/',
                    variant: CatchTextVariant.labelTopBarContext,
                    tone: CatchTextTone.tertiary,
                  ),
                ),
              ],
              if (titleText != null)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: contextText == null
                        ? constraints.maxWidth
                        : constraints.maxWidth *
                              CatchLayout.topBarTrailingMaxRatio,
                  ),
                  child: titleText,
                ),
              if (statusText != null) Flexible(child: statusText),
            ],
          );
          final height = rowHeight;
          final baseline = rowBaseline;
          return height == null || baseline == null
              ? row
              : SizedBox(
                  height: height,
                  child: Baseline(
                    baseline: baseline,
                    baselineType: TextBaseline.alphabetic,
                    child: row,
                  ),
                );
        },
      );
    } else {
      titles = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: CatchTopBarTokens.titleStackGap,
        children: [?contextText, ?titleText, ?statusText],
      );
      final revealed = variant == CatchTopBarVariant.subject
          ? scope?.collapse
          : collapse;
      if (revealed != null) {
        titles = CatchTopBarTitleReveal(collapse: revealed, child: titles);
      }
    }

    // Every way with the title, then the narrowest without it.
    final rows = [
      for (final (trailing, titled) in [
        for (final trailing in trailingRows) (trailing, true),
        (trailingRows.last, false),
      ])
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: wide
                ? CatchTopBarTokens.wideRowHeight
                : CatchTopBarTokens.compactRowMinHeight,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading,
                const SizedBox(width: CatchTopBarTokens.leadingGap),
              ],
              Expanded(
                child: AnimatedOpacity(
                  opacity: overMedia ? 0 : 1,
                  duration: CatchMotion.quick,
                  child: titled
                      ? ExcludeSemantics(excluding: overMedia, child: titles)
                      : const SizedBox.shrink(),
                ),
              ),
              if (trailing.isNotEmpty) ...[
                const SizedBox(width: CatchTopBarTokens.trailingGap),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: CatchTopBarTokens.trailingItemGap,
                  children: trailing,
                ),
              ],
            ],
          ),
        ),
    ];
    double extentOf(
      ({CatchTopBarButton? glyph, List<CatchTopBarButton> labels, bool wrap})
      fit,
      double titleWidth,
    ) => CatchTopBarTokens.compactRowExtent(
      title: titleWidth,
      leading: leading != null,
      glyphs: actions.length + (fit.glyph == null ? 0 : 1),
      others: [
        if (live != null) CatchBadge.liveWidthOf(context, live),
        for (final text in fit.labels) labelWidth(text.label, wrap: fit.wrap),
      ],
    );
    // The first way that leaves the title whole, else the narrowest.
    final row = title == null || trailingRows.length == 1
        ? rows.first
        : LayoutBuilder(
            builder: (_, constraints) {
              final titleWidth = textWidth(title, CatchTextVariant.titleTopBar);
              final fitting = fits.indexWhere(
                (fit) => extentOf(fit, titleWidth) <= constraints.maxWidth,
              );
              if (fitting >= 0) return rows[fitting];
              // At large text the actions can leave no room for even one word
              // of the title, which then takes a line of its own under them.
              final word = title
                  .split(' ')
                  .map((word) => textWidth(word, CatchTextVariant.titleTopBar))
                  .reduce(math.max);
              if (!titleWraps ||
                  extentOf(fits.last, word) <= constraints.maxWidth) {
                return rows[trailingRows.length - 1];
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  rows.last,
                  Padding(
                    padding: EdgeInsetsDirectional.only(start: leadingInset),
                    child: titles,
                  ),
                ],
              );
            },
          );
    // A phone step bar draws its segmented meter under the row, read as its
    // position; the wide row has the breadcrumb.
    final content = step == null || wide
        ? row
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: CatchTopBarTokens.stepMeterGap,
            children: [
              row,
              Padding(
                padding: EdgeInsetsDirectional.only(start: leadingInset),
                child: Semantics(
                  label: step.label,
                  child: ExcludeSemantics(
                    child: Row(
                      spacing: CatchTopBarTokens.stepSegmentGap,
                      children: [
                        for (var index = 1; index <= step.total; index++)
                          Expanded(
                            child: SizedBox(
                              height: CatchTopBarTokens.stepSegmentHeight,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: index <= step.index
                                      ? tokens.primary
                                      : tokens.track,
                                  borderRadius: BorderRadius.circular(
                                    CatchRadius.pill,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
    final padding = EdgeInsetsDirectional.fromSTEB(
      gutter - leadingInset,
      safeTop + (wide ? 0 : CatchTopBarTokens.compactPaddingTop),
      gutter,
      wide ? 0 : CatchTopBarTokens.compactPaddingBottom,
    );

    final navigation = this.navigation;
    final bar = navigation == null
        ? Padding(padding: padding, child: content)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(padding: padding, child: content),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  0,
                  gutter,
                  CatchTopBarTokens.navigationPaddingBottom,
                ),
                child: navigation,
              ),
            ],
          );
    // A wide row's titles split their leading evenly, as on the design
    // canvas, whatever their ancestors set, so bars in neighbouring panes
    // match. Compact bars keep what they inherit.
    return CatchTopBarScope(
      tone: tone,
      child: DefaultTextStyle.merge(
        style: TextStyle(
          leadingDistribution: wide ? TextLeadingDistribution.even : null,
        ),
        child: collapse != null
            // The bar takes its own taps, never the page's under it.
            ? MetaData(
                behavior: HitTestBehavior.opaque,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CatchTopBarGround(collapse: collapse),
                    ),
                    bar,
                  ],
                ),
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: moment || overMedia ? null : tokens.ground,
                ),
                position: DecorationPosition.background,
                child: DecoratedBox(
                  // The hairline paints inside the bar, so it never moves the
                  // body.
                  decoration: BoxDecoration(
                    border: scrolled && !overMedia
                        ? Border(bottom: BorderSide(color: tokens.line))
                        : const Border(),
                  ),
                  position: DecorationPosition.foreground,
                  child: bar,
                ),
              ),
      ),
    );
  }
}
