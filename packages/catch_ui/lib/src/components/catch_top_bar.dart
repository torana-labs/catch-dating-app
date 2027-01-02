import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_action_menu.dart';
import 'package:catch_ui/src/components/catch_avatar.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_banner.dart';
import 'package:catch_ui/src/components/catch_banner_status_scope.dart';
import 'package:catch_ui/src/components/catch_search_field.dart';
import 'package:catch_ui/src/components/catch_top_bar_back_action.dart';
import 'package:catch_ui/src/components/catch_top_bar_capsule_surface.dart';
import 'package:catch_ui/src/components/catch_top_bar_fade_surface.dart';
import 'package:catch_ui/src/components/catch_top_bar_parts.dart';
import 'package:catch_ui/src/components/catch_top_bar_scope.dart';
import 'package:catch_ui/src/components/catch_top_bar_search.dart';
import 'package:catch_ui/src/components/catch_top_bar_title_transition.dart';
import 'package:catch_ui/src/components/catch_top_bar_trailing.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_pane_edge.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/patterns/catch_screen_title_scope.dart';
import 'package:catch_ui/src/patterns/catch_workspace_header_layout.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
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
///   a covering bar with no title.
/// * Surface. A `subject` bar floats over its hero, transparent, until the
///   page's heading has scrolled under it; a bar the page scrolls under is
///   clear at the top of the page and a see-through strip of its ground after;
///   every other bar sits on the ground and shows its hairline once the body
///   scrolls.
/// * Controls. Every control is [CatchTopBarTokens.controlExtent] tall in the
///   one bordered, see-through capsule, on every bar and window. One icon is a
///   circle; icons share a capsule, with the label after them. No control is
///   filled: the one solid button on a page is its dock's.
/// * Add-ons. The [kicker] names the record a pushed screen belongs to (an
///   event, form or program, never the organizer) above the title; [status]
///   reads under it; [step] adds the position and a segmented meter; [live]
///   leads the trailing items with the live badge; [navigation] holds a
///   screen's view switcher under the titles. What holds for the whole app,
///   such as being offline, is the last line of every bar (`CatchBanner`).
///
/// On medium and expanded windows every bar but a moment is one 56 px row:
/// the kicker or step becomes a muted breadcrumb before the title and the
/// status follows it. A `tabHome` bar on an expanded window starts its
/// trailing items with the fixed [search] field; otherwise a top bar holds no
/// search or footer, which belong to the body.
///
/// On a phone the title gives way last. When it and the text actions do not
/// fit on one line, measured at the reader's text size, the [button] shows
/// its icon; then the title takes a second line; then it moves under the
/// actions.
class CatchTopBar extends StatelessWidget {
  const CatchTopBar({
    super.key,
    required this.variant,
    this.title,
    this.subBrand,
    this.kicker,
    this.status,
    this.identity,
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
  ///
  /// On a phone page with a title card it is the one fact the small bar keeps
  /// once the card has scrolled away, such as "₹41,400 in December".
  final String? status;

  /// Who or what the title names: its avatar, and what a tap on it opens.
  final CatchTopBarIdentity? identity;
  final CatchTopBarBack? back;

  /// A second labelled action, before [button]: "Finish later" beside "Next".
  final CatchTopBarAction? action;

  /// The screen's main action, last in the bar.
  final CatchTopBarAction? button;

  /// Toolbar icons, then at most one `CatchActionMenu`, before the labelled
  /// actions. A labelled action goes in [button] or [action], and a fact about
  /// the screen in [status]: the bar counts each of these as one icon when it
  /// makes room for the title.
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

  /// How far a phone's one-line bar reaches down from the top of the screen,
  /// for a map that frames its pins clear of it.
  static double floatingExtentOf(BuildContext context) =>
      MediaQuery.paddingOf(context).top +
      CatchTopBarTokens.compactPaddingTop +
      CatchTopBarTokens.controlExtent;

  @override
  Widget build(BuildContext context) {
    assert(CatchActionMenu.debugOneIn(context));
    final tokens = CatchTokens.of(context);
    final sizeClass = CatchRootScope.sizeClassOf(context);
    final scrolled = CatchScreenScope.scrolledOf(context);
    final safeTop = MediaQuery.paddingOf(context).top;
    final gutter = CatchRootScope.gutterOf(context);
    // Over panes it starts where the first pane's words do.
    final start = CatchPaneEdgeScope.startOf(context) ?? gutter;
    final moment = variant == CatchTopBarVariant.moment;
    final wide = shapeOf(context) != CatchWindowSize.compact && !moment;
    // How the title moves on a page that scrolls under this bar; null for a
    // bar that keeps its own place.
    final scope = CatchScreenTitleScope.maybeOf(context);
    final collapse = (scope?.overBody ?? false) ? scope!.collapse : null;
    final carded = scope?.carded ?? false;
    // A subject bar floats over its hero until the page's heading reaches it.
    final titled = CatchScreenScope.maybeOf(context)?.titled ?? false;
    final hero = variant == CatchTopBarVariant.subject;
    final overMedia = hero && !titled;
    // A line of text needs the bar's ground, even over a hero.
    final statuses = CatchBannerStatusScope.of(context);
    final clear = moment || overMedia && statuses.isEmpty;
    // Over a body that scrolls itself the title is always small.
    final settled = scope?.settled ?? false;
    // A page under its hero has a heading to wait for; a full-screen map none.
    final titleWaits = overMedia && !settled;
    // A pushed phone page has no bar, only pieces floating over it.
    final floating =
        !wide &&
        scope != null &&
        (hero || collapse != null) &&
        (hero || variant == CatchTopBarVariant.tool);
    final titleRole = floating
        ? CatchTextVariant.titleRow
        : CatchTextVariant.titleTopBar;
    final step = this.step;
    // Over a title card the bar leaves the context line to it and keeps its
    // status for when the card has gone; beside one, on a wide row, the card
    // already says what the status would.
    final contextLine = moment || carded && collapse != null
        ? null
        : step?.label ?? kicker;
    final status = moment || carded && collapse == null ? null : this.status;

    // Leading: back or close. A tab's own bar has none, and a moment closes.
    final back = this.back;
    final leading = back == null
        ? null
        : CatchTopBarBackAction(
            !moment || back.close
                ? back
                : CatchTopBarBack(
                    label: back.label,
                    onPressed: back.onPressed,
                    close: true,
                  ),
          );

    final subBrand = this.subBrand;
    // A moment is close alone: it draws no titles.
    final title = moment ? null : this.title;

    // Trailing: search, the live badge, the icons, then the labelled
    // actions, in that order.
    final search =
        variant == CatchTopBarVariant.tabHome &&
            sizeClass == CatchWindowSize.expanded
        ? this.search
        : null;
    final button = this.button;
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
          child: CatchSearchField.bar(
            value: search.value,
            placeholder: search.placeholder,
            onChanged: search.onChanged,
          ),
        ),
      if (live != null) CatchBadge.live(label: live),
    ];
    final trailing = CatchTopBarTrailing(
      context: context,
      leadItems: leadItems,
      live: live,
      actions: actions,
      quiet: action,
      main: button,
      iconOnly: !wide && button?.compact == CatchTopBarActionMode.icon,
      // Only a phone row beside a typed title has more than one way: the
      // brand's wordmark shrinks to fit instead.
      yields: !wide && title != null && subBrand == null,
    );
    final trailingRows = trailing.rows;

    // A phone's title takes a second line where one is too short, and more under
    // enlarged text. The wordmark keeps one, as does the title of a bar over a
    // title card, which shows it whole. One hidden over a hero makes no room.
    final enlarged =
        MediaQuery.textScalerOf(context).scale(1) >=
        CatchTopBarTokens.titleWrapTextScale;
    final titleMayWrap =
        !titleWaits && !(carded && collapse != null) && subBrand == null;
    final titleWraps = titleMayWrap && enlarged;
    final titleLines = titleWraps
        ? CatchTopBarTokens.largeTextTitleLines
        : titleMayWrap && !wide
        ? 2
        : 1;
    // The lines beside it wrap as it does before they are cut.
    final lineLines = wide
        ? 1
        : enlarged
        ? CatchTopBarTokens.largeTextTitleLines
        : 2;
    Widget? titleText = title == null
        ? null
        : Semantics(
            header: true,
            // With a sub-brand the title is the brand wordmark, drawn rather
            // than typed: one line that never wraps, the sub-brand in coral.
            child: subBrand == null
                ? CatchText(
                    title,
                    variant: titleRole,
                    maxLines: titleLines,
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
    if (titleText != null && collapse != null && !settled && subBrand == null) {
      // Enlarged text already makes the title large, so it grows less.
      titleText = CatchTopBarTitleTransition(
        collapse: collapse,
        largeScale: math.max(
          1,
          CatchTopBarTokens.largeTitleSize /
              (MediaQuery.textScalerOf(
                context,
              ).scale(titleRole.style(sizeClass).fontSize!)),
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
            maxLines: lineLines,
          );
    Widget? statusText = status == null
        ? null
        : CatchText(
            status,
            variant: CatchTextVariant.bodyTopBarStatus,
            tone: CatchTextTone.secondary,
            maxLines: lineLines,
          );

    if (collapse != null && !settled) {
      if (contextText != null) {
        contextText = CatchTopBarLineTransition(
          collapse: collapse,
          away: -CatchTopBarTokens.largeTitleClearance,
          child: contextText,
        );
      }
      if (statusText != null) {
        statusText = CatchTopBarLineTransition(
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
      // sidebar's brand share one line.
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
          // The title gives way last: a breadcrumb with no room for a word
          // beside it is left out.
          const gap = CatchTopBarTokens.breadcrumbGap;
          const crumb = CatchTextVariant.labelTopBarContext;
          final room = math.max(
            0.0,
            constraints.maxWidth - (statusText == null ? 0 : gap),
          );
          final separator = trailing.textWidth('/', crumb) + gap * 2;
          final crumbWidth = contextLine == null
              ? 0.0
              : trailing.textWidth(contextLine, crumb);
          final crumbed =
              contextLine != null &&
                  // A step's position stands nowhere else on a wide window.
                  step != null ||
              contextLine != null &&
                  room -
                          separator -
                          (title == null
                              ? 0
                              : trailing.textWidth(title, titleRole)) >=
                      math.min(
                            crumbWidth,
                            CatchTopBarTokens.breadcrumbMinWidth,
                          ) *
                          (statusText == null ? 1 : 2);
          final row = Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: gap,
            children: [
              if (crumbed && contextText != null) ...[
                Flexible(child: contextText),
                const ExcludeSemantics(
                  child: CatchText(
                    '/',
                    variant: crumb,
                    tone: CatchTextTone.tertiary,
                  ),
                ),
              ],
              if (titleText != null)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: math.max(
                      0,
                      room -
                          (crumbed ? separator : 0) -
                          (step == null ? 0 : crumbWidth),
                    ),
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
      if (revealed != null && !floating) {
        titles = CatchTopBarRevealTransition(collapse: revealed, child: titles);
      }
    }
    final identity = this.identity;
    final titleFloats = floating && titleText != null;
    if (titleFloats) {
      titles = Padding(
        padding: EdgeInsetsDirectional.only(
          start: identity == null
              ? CatchTopBarTokens.labelPadding
              : CatchTopBarTokens.avatarInset,
          end: CatchTopBarTokens.labelPadding,
          // A title of more lines keeps clear of the capsule's edge.
          top: CatchSpacing.s1,
          bottom: CatchSpacing.s1,
        ),
        child: identity == null
            ? titles
            : Row(
                mainAxisSize: MainAxisSize.min,
                spacing: CatchTopBarTokens.avatarGap,
                children: [
                  ExcludeSemantics(
                    child: CatchAvatar.system(
                      size: CatchAvatarSize.md,
                      name: identity.name,
                      imageUrl: identity.imageUrl,
                    ),
                  ),
                  Flexible(child: titles),
                ],
              ),
      );
    }
    if (identity case CatchTopBarIdentity(:final onPressed?, :final label?)) {
      titles = MergeSemantics(
        child: Semantics(
          button: true,
          hint: label,
          child: Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: CatchPressSurface(
              onTap: onPressed,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(
                  Radius.circular(CatchTopBarTokens.controlRadius),
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: CatchTopBarTokens.controlExtent,
                ),
                child: Center(widthFactor: 1, heightFactor: 1, child: titles),
              ),
            ),
          ),
        ),
      );
    }
    if (titleFloats) {
      titles = Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: CatchTopBarCapsuleSurface(
          collapse: settled ? null : scope.collapse,
          child: CatchTopBarRevealTransition(
            collapse: scope.collapse,
            child: titles,
          ),
        ),
      );
    }

    // Every way with the title, then every way without it.
    final rows = [
      for (final titled in const [true, false])
        for (final items in trailingRows)
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: wide
                  ? CatchTopBarTokens.wideRowHeight
                  : CatchTopBarTokens.controlExtent,
            ),
            child: Row(
              children: [
                if (leading != null) ...[
                  leading,
                  const SizedBox(width: CatchTopBarTokens.controlGap),
                ],
                // On their own line the actions take a second where they must.
                Expanded(
                  child: titled
                      ? AnimatedOpacity(
                          opacity: titleWaits ? 0 : 1,
                          duration: CatchMotion.quick,
                          child: ExcludeSemantics(
                            excluding: titleWaits,
                            child: titles,
                          ),
                        )
                      : Wrap(
                          alignment: WrapAlignment.end,
                          spacing: CatchTopBarTokens.controlGap,
                          runSpacing: CatchTopBarTokens.controlGap,
                          children: items,
                        ),
                ),
                if (titled && items.isNotEmpty) ...[
                  const SizedBox(width: CatchTopBarTokens.controlGap),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: CatchTopBarTokens.controlGap,
                    children: items,
                  ),
                ],
              ],
            ),
          ),
    ];
    // The first way that leaves the title whole, else the narrowest.
    final row = title == null
        ? rows.first
        : LayoutBuilder(
            builder: (_, constraints) {
              // A floating title is in a capsule of its own, with any avatar.
              final held = !floating
                  ? 0.0
                  : CatchTopBarTokens.labelPadding * 2 +
                        (identity == null
                            ? 0
                            : CatchTopBarTokens.controlExtent);
              double extentOf(CatchTopBarFit fit, double titleWidth) =>
                  trailing.rowExtent(
                    fit,
                    title: titleWidth + held,
                    leading: leading != null,
                  );
              // A label wraps only where the title can't stand under it.
              bool allows(CatchTopBarFit fit) =>
                  !fit.wrap || titleLines == 1 || floating;
              final titleWidth = trailing.textWidth(title, titleRole);
              final fitting = trailing.fits.indexWhere(
                (fit) =>
                    allows(fit) &&
                    extentOf(fit, titleWidth) <= constraints.maxWidth,
              );
              double besideOf(CatchTopBarFit fit) =>
                  constraints.maxWidth - extentOf(fit, 0);
              // The title takes a second line before a label does.
              final folded = titleLines == 1
                  ? -1
                  : trailing.fits.indexWhere(
                      (fit) =>
                          allows(fit) &&
                          trailing.foldsIn(besideOf(fit), title, titleRole, [
                            (contextLine, CatchTextVariant.labelTopBarContext),
                            (status, CatchTextVariant.bodyTopBarStatus),
                          ], most: lineLines),
                      trailing.glyphFit,
                    );
              if (fitting >= 0 &&
                  (folded < 0 || !trailing.fits[fitting].wrap)) {
                return rows[fitting];
              }
              if (folded >= 0) return rows[folded];
              final own = trailing.fits.indexWhere((fit) => besideOf(fit) >= 0);
              if (leading == null && trailingRows.last.isEmpty ||
                  // A title in a capsule stays between its neighbours.
                  (titleLines == 1 || floating && !titleWraps) &&
                      besideOf(trailing.fits.last) >= 0) {
                return rows[trailingRows.length - 1];
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: CatchTopBarTokens.controlGap,
                children: [
                  rows[own < 0 ? rows.length - 1 : trailingRows.length + own],
                  titles,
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
              Semantics(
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
            ],
          );
    final navigation = this.navigation;
    final end = navigation == null
        ? CatchTopBarTokens.compactPaddingBottom
        : CatchTopBarTokens.navigationPaddingBottom;
    // The clear part of a link's tap target counts as space around its line.
    final around = statuses.any((status) => status.action != null)
        ? math.max(0.0, end - CatchBanner.targetSlackOf(context))
        : end;
    // Always a column, so a line that comes or goes moves nothing else.
    final bar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            start,
            safeTop + (wide ? 0 : CatchTopBarTokens.compactPaddingTop),
            gutter,
            wide
                ? navigation != null || statuses.isEmpty
                      ? 0
                      // The row is taller than its controls already.
                      : math.max(
                          0,
                          around -
                              (CatchTopBarTokens.wideRowHeight -
                                      CatchTopBarTokens.controlExtent) /
                                  2,
                        )
                : navigation == null
                ? around
                : CatchTopBarTokens.compactPaddingBottom,
          ),
          child: content,
        ),
        for (final line in [
          ?navigation,
          if (statuses.isNotEmpty) CatchBanner.statuses(statuses: statuses),
        ])
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(start, 0, gutter, around),
            child: line,
          ),
      ],
    );
    // A wide row's titles split their leading evenly, as on the design
    // canvas, whatever their ancestors set, so bars in neighbouring panes
    // match. Compact bars keep what they inherit.
    return CatchTopBarScope(
      child: DefaultTextStyle.merge(
        style: TextStyle(
          leadingDistribution: wide ? TextLeadingDistribution.even : null,
        ),
        child: floating
            // The pieces over a page that fades out under them. They take the
            // taps meant for what they cover, but for a hero, which stays in
            // reach.
            ? MetaData(
                behavior: hero
                    ? HitTestBehavior.deferToChild
                    : HitTestBehavior.opaque,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CatchTopBarFadeSurface(
                        collapse: scope.collapse,
                        overHero: hero,
                        // A view switcher and a line of text stand on solid
                        // ground: only the edge fades.
                        always: hero && statuses.isNotEmpty,
                        overlap: navigation == null && statuses.isEmpty
                            ? CatchTopBarTokens.fadeOverlap
                            : end,
                      ),
                    ),
                    bar,
                  ],
                ),
              )
            : collapse != null
            // The bar takes its own taps, never the page's under it.
            ? MetaData(
                behavior: HitTestBehavior.opaque,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CatchTopBarSurface(collapse: collapse),
                    ),
                    bar,
                  ],
                ),
              )
            : DecoratedBox(
                decoration: BoxDecoration(color: clear ? null : tokens.ground),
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
