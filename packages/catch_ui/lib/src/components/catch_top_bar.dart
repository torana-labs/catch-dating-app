import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_avatar.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_search_field.dart';
import 'package:catch_ui/src/components/catch_top_bar_search.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/patterns/catch_workspace_back_scope.dart';
import 'package:catch_ui/src/patterns/catch_workspace_pane_scaffold.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// The six app tops. `tabHome` is a tab's own screen, `tool` a sub-screen
/// with back, `subject` sits over a hero, `step` is a step in a flow,
/// `live` is the night console and `moment` is a full-screen moment with
/// close only. The system's `site` header is web-only.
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

/// The one labelled button of a top bar, such as "New event" or "Save
/// changes". The bar sizes it for the window, as it does its text action:
/// medium on compact windows and small on the wide 56 px row. The screen picks
/// only its label, icon, variant, status and how it shows on a compact row.
@immutable
class CatchTopBarButton {
  const CatchTopBarButton({
    this.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.variant = CatchButtonVariant.primary,
    this.status = CatchButtonStatus.idle,
    this.compact = CatchTopBarButtonMode.button,
  }) : assert(
         compact == CatchTopBarButtonMode.button || icon != null,
         'An icon on a compact row needs the icon.',
       );

  final Key? key;
  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// An icon before the label.
  final IconData? icon;
  final CatchButtonVariant variant;
  final CatchButtonStatus status;

  /// How the bar shows the button on a compact row. A bar whose title would
  /// be cut asks for [CatchTopBarButtonMode.icon]; the label becomes the
  /// icon's tooltip and screen-reader label.
  final CatchTopBarButtonMode compact;
}

/// How a [CatchTopBarButton] shows on a compact top bar row.
enum CatchTopBarButtonMode {
  /// The labelled button, sized medium.
  button,

  /// The bordered icon action, with the label as its tooltip and semantics.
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

  /// The caller's localized position, such as "Step 2 of 5": the compact
  /// kicker, the wide breadcrumb and the meter's screen-reader label.
  final String label;
}

/// Who a tab-home bar acts as on a phone: the organizer's avatar, which
/// opens the switcher. On wider windows the navigation's header carries it.
@immutable
class CatchTopBarIdentity {
  const CatchTopBarIdentity({
    required this.name,
    required this.label,
    this.photoUrl,
    this.initials,
    this.onTap,
  });

  /// The name behind the avatar's initials.
  final String name;

  /// The press label, such as "Lantern Lane Social. Switch organiser".
  final String label;
  final String? photoUrl;
  final String? initials;
  final VoidCallback? onTap;
}

/// The top of every screen, in the system's six app variants.
///
/// On medium and expanded windows every variant but [CatchTopBarVariant.moment]
/// is one 56 px row: back or close as a small ghost icon button, the kicker as a
/// muted breadcrumb before a one-line title, then the live badge, the text
/// action, the [button] and [actions]. On compact windows each variant has its own shape:
/// `tabHome` puts the kicker over a section-size title, `step` adds a
/// segmented meter, `moment` shows close only, and `tool`, `subject` and
/// `live` are a three-column row of back, titles and actions.
///
/// The bar reads [CatchScreenScope]: it shows its hairline only once the body
/// has scrolled, and a `subject` bar stays transparent over its hero (titles
/// hidden) until then. A `tabHome` bar ends with its [identity] on compact
/// windows and starts its actions with the fixed [search] field on expanded
/// ones; otherwise a top bar holds no search or footer, which belong to the
/// body. A screen with switched views puts its switcher in [navigation].
class CatchTopBar extends StatelessWidget {
  const CatchTopBar({
    super.key,
    required this.variant,
    this.title,
    this.subBrand,
    this.kicker,
    this.back,
    this.action,
    this.button,
    this.actions = const <Widget>[],
    this.step,
    this.live,
    this.identity,
    this.search,
    this.navigation,
  });

  final CatchTopBarVariant variant;
  final String? title;

  /// A product line after the [title], such as "Host": the title is then the
  /// brand's wordmark, with the sub-brand in the secondary tone on the same
  /// line and at the same size.
  final String? subBrand;

  /// Above the title on compact bars (below it on `live`); a breadcrumb before
  /// it on wide bars.
  final String? kicker;
  final CatchTopBarBack? back;
  final CatchTopBarAction? action;

  /// The one labelled button, after the text action; the bar sizes it.
  final CatchTopBarButton? button;

  /// Icon actions and menus, after the [button]. A labelled button goes in
  /// [button] and a quiet text button in [action].
  final List<Widget> actions;

  /// `step` only: the position, the meter and the breadcrumb.
  final CatchTopBarStep? step;

  /// The live badge, such as "Live · 9:04 PM".
  final String? live;

  /// `tabHome` on compact windows: the avatar at the end of the bar.
  final CatchTopBarIdentity? identity;

  /// `tabHome` on expanded windows: a search field before the actions,
  /// 240 to 360 px wide.
  final CatchTopBarSearch? search;

  /// Below the titles: the switcher between a screen's views, which stays
  /// with the header while the body scrolls. The hairline paints under it.
  final Widget? navigation;

  /// The search field's share of the window, between its 240 and 360 px.
  static const double _searchWidthRatio = 0.28;

  /// The text scale from which a title may take two lines instead of one.
  static const double _titleWrapTextScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final tokens = CatchTokens.of(context);
    final sizeClass = CatchRootScope.sizeClassOf(context);
    final scrolled = CatchScreenScope.scrolledOf(context);
    final safeTop = MediaQuery.paddingOf(context).top;
    final gutter = switch (sizeClass) {
      CatchWindowSize.compact => GeneratedCatchLayoutTokens.gutterCompact,
      CatchWindowSize.medium => GeneratedCatchLayoutTokens.gutterMedium,
      CatchWindowSize.expanded => GeneratedCatchLayoutTokens.gutterExpanded,
    };
    // In a workspace the bar takes the window's shape, not its pane's: a
    // narrow list pane or the sidebar beside a wide one still draws the one
    // 56 px row, so every pane title sits on one baseline.
    final shapeClass = CatchWorkspaceHeaderLayout.contains(context)
        ? CatchWindowSize.fromWidth(MediaQuery.sizeOf(context).width)
        : sizeClass;
    final wide =
        shapeClass != CatchWindowSize.compact &&
        variant != CatchTopBarVariant.moment;
    final subject = variant == CatchTopBarVariant.subject;
    final transparent =
        variant == CatchTopBarVariant.moment || (subject && !scrolled);
    final titlesHidden = subject && !scrolled;
    final localizations = MaterialLocalizations.of(context);
    final back = this.back;
    final backLabel =
        back?.label ??
        (back?.close ?? false
            ? localizations.closeButtonTooltip
            : localizations.backButtonTooltip);
    // A workspace pane goes back through its scope, not the Navigator.
    final onBack =
        back?.onPressed ??
        CatchWorkspaceBackScope.maybeOf(context) ??
        () => Navigator.of(context).maybePop();
    final backIcon = back?.close ?? false ? CatchIcons.close : CatchIcons.back;
    final action = this.action;
    final step = this.step;
    final navigation = this.navigation;
    final crumb = variant == CatchTopBarVariant.step && step != null
        ? step.label
        : kicker;
    final tabHome = variant == CatchTopBarVariant.tabHome;
    final search = tabHome && sizeClass == CatchWindowSize.expanded
        ? this.search
        : null;
    final identity = tabHome && sizeClass == CatchWindowSize.compact
        ? this.identity
        : null;
    final trailing = <Widget>[
      if (search != null)
        SizedBox(
          width: (MediaQuery.sizeOf(context).width * _searchWidthRatio).clamp(
            GeneratedCatchLayoutTokens.sidebar,
            GeneratedCatchLayoutTokens.paneList,
          ),
          child: CatchSearchField.expanded(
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
      if (live case final live?) CatchBadge.live(label: live),
      if (action != null)
        CatchButton(
          label: action.label,
          onPressed: action.onPressed,
          variant: CatchButtonVariant.quiet,
          size: wide ? CatchButtonSize.sm : CatchButtonSize.md,
        ),
      if (button case final button?
          when !wide && button.compact == CatchTopBarButtonMode.icon)
        CatchIconAction.toolbar(
          key: button.key,
          icon: button.icon!,
          tooltip: button.label,
          onPressed: button.status == CatchButtonStatus.idle
              ? button.onPressed
              : null,
        )
      else if (button case final button?)
        CatchButton(
          key: button.key,
          label: button.label,
          onPressed: button.onPressed,
          variant: button.variant,
          status: button.status,
          leading: button.icon == null ? null : CatchIcon(button.icon!),
          size: wide ? CatchButtonSize.sm : CatchButtonSize.md,
        ),
      ...actions,
      if (identity != null)
        Semantics(
          button: true,
          label: identity.label,
          child: ExcludeSemantics(
            child: InkWell(
              onTap: identity.onTap,
              customBorder: const CircleBorder(),
              child: CatchAvatar(
                size: GeneratedCatchSizeTokens.avatarMd,
                name: identity.name,
                imageUrl: identity.photoUrl,
                initials: identity.initials,
              ),
            ),
          ),
        ),
    ];
    final trailingRow = trailing.isEmpty
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: CatchSpacing.s2,
            children: trailing,
          );
    // Under enlarged text a tool or subject title may take a second line and
    // the bar grows to fit it. The live console keeps one line beside its badge.
    final titleWraps =
        (variant == CatchTopBarVariant.tool ||
            variant == CatchTopBarVariant.subject) &&
        MediaQuery.textScalerOf(context).scale(1) >= _titleWrapTextScale;
    final titleLines = titleWraps ? 2 : 1;
    // With a sub-brand the title is the brand's wordmark: one line that never
    // wraps, the sub-brand in the secondary tone.
    final subBrand = this.subBrand;
    final wordmark = title == null || subBrand == null
        ? null
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(text: title),
                TextSpan(
                  text: ' $subBrand',
                  style: TextStyle(
                    color: CatchTextTone.secondary.color(tokens),
                  ),
                ),
              ],
            ),
            style: CatchTextVariant.displaySm
                .style(sizeClass)
                .copyWith(color: tokens.ink),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          );
    // The wide row stands its title line (breadcrumb, title or wordmark) on
    // a one-line bar title's baseline, centred in the row, so titles of any
    // size in neighbouring panes and the sidebar's brand share one line.
    double? rowHeight;
    double? rowBaseline;
    if (wide && titleLines == 1) {
      final painter = TextPainter(
        text: TextSpan(
          text: title ?? '',
          style: DefaultTextStyle.of(context).style
              .merge(CatchTextVariant.titleBar.style(sizeClass))
              .copyWith(leadingDistribution: TextLeadingDistribution.even),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      rowHeight = math.max(CatchLayout.topBarHeight, painter.height);
      rowBaseline =
          (rowHeight - painter.height) / 2 +
          painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      painter.dispose();
    }
    final titleText = title == null
        ? null
        : Semantics(
            header: true,
            child:
                wordmark ??
                CatchText(
                  title!,
                  variant: CatchTextVariant.titleBar,
                  maxLines: titleLines,
                ),
          );
    final kickerText = kicker == null
        ? null
        : CatchText(
            kicker!,
            variant: CatchTextVariant.labelKicker,
            tone: CatchTextTone.secondary,
            maxLines: 1,
          );

    final Widget content;
    final EdgeInsets padding;
    if (wide) {
      padding = EdgeInsets.fromLTRB(gutter, safeTop, gutter, 0);
      content = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CatchLayout.topBarHeight),
        child: Row(
          spacing: CatchSpacing.s3,
          children: [
            if (back != null)
              CatchIconAction.icon(
                icon: backIcon,
                tooltip: backLabel,
                onPressed: onBack,
                variant: CatchIconActionVariant.plain,
                size: GeneratedCatchSizeTokens.controlSm,
              ),
            Expanded(
              child: AnimatedOpacity(
                opacity: titlesHidden ? 0 : 1,
                duration: CatchMotion.quick,
                child: ExcludeSemantics(
                  excluding: titlesHidden,
                  child: LayoutBuilder(
                    // The breadcrumb gives way before the title does.
                    builder: (context, constraints) {
                      final row = Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        spacing: CatchSpacing.s2,
                        children: [
                          if (crumb != null) ...[
                            Flexible(
                              child: CatchText(
                                crumb,
                                tone: CatchTextTone.secondary,
                                maxLines: 1,
                              ),
                            ),
                            const ExcludeSemantics(
                              child: CatchText(
                                '/',
                                tone: CatchTextTone.tertiary,
                              ),
                            ),
                          ],
                          if (titleText != null)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: crumb == null
                                    ? constraints.maxWidth
                                    : constraints.maxWidth *
                                          CatchLayout.topBarTrailingMaxRatio,
                              ),
                              child: titleText,
                            ),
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
                  ),
                ),
              ),
            ),
            ?trailingRow,
          ],
        ),
      );
    } else {
      padding = EdgeInsets.fromLTRB(
        gutter,
        safeTop +
            (variant == CatchTopBarVariant.tabHome
                ? CatchSpacing.s3
                : CatchSpacing.s2),
        gutter,
        CatchSpacing.s2,
      );
      const rowHeight = BoxConstraints(
        minHeight: GeneratedCatchSizeTokens.controlMd,
      );
      final outlinedBack = back == null
          ? null
          : CatchIconAction.icon(
              icon: backIcon,
              tooltip: backLabel,
              onPressed: onBack,
              variant: subject
                  ? CatchIconActionVariant.float
                  : CatchIconActionVariant.bordered,
              size: GeneratedCatchSizeTokens.controlMd,
            );
      content = switch (variant) {
        // The kicker takes the full width on its own line, above the title
        // and the actions: actions of any width never wrap it.
        CatchTopBarVariant.tabHome => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: CatchSpacing.s1,
          children: [
            ?kickerText,
            // The title row is always a control tall, so the title sits
            // in the same place with actions or without them.
            ConstrainedBox(
              constraints: rowHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: CatchSpacing.s3,
                children: [
                  Expanded(
                    child: title == null
                        ? const SizedBox.shrink()
                        : Semantics(
                            header: true,
                            child:
                                wordmark ??
                                CatchText(
                                  title!,
                                  variant: CatchTextVariant.displaySection,
                                ),
                          ),
                  ),
                  ?trailingRow,
                ],
              ),
            ),
          ],
        ),
        CatchTopBarVariant.step => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: CatchSpacing.micro14,
          children: [
            ConstrainedBox(
              constraints: rowHeight,
              child: Row(
                spacing: CatchSpacing.s3,
                children: [
                  ?outlinedBack,
                  if (crumb != null)
                    Expanded(
                      // The counter sits at the far edge, opposite Back.
                      child: CatchText(
                        crumb,
                        variant: CatchTextVariant.labelKicker,
                        tone: CatchTextTone.secondary,
                        maxLines: 1,
                        align: trailingRow == null
                            ? TextAlign.end
                            : TextAlign.start,
                      ),
                    ),
                  ?trailingRow,
                ],
              ),
            ),
            if (step != null)
              Semantics(
                label: step.label,
                child: ExcludeSemantics(
                  child: Row(
                    spacing: CatchSpacing.s1,
                    children: [
                      for (var index = 1; index <= step.total; index++)
                        Expanded(
                          child: SizedBox(
                            height: GeneratedCatchStrokeTokens.meterSm,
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
            if (title != null)
              Semantics(
                header: true,
                child: CatchText(
                  title!,
                  variant: CatchTextVariant.displaySection,
                ),
              ),
          ],
        ),
        CatchTopBarVariant.moment => ConstrainedBox(
          constraints: rowHeight,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (back != null)
                CatchIconAction.icon(
                  icon: CatchIcons.close,
                  tooltip: back.label ?? localizations.closeButtonTooltip,
                  onPressed: onBack,
                  variant: CatchIconActionVariant.plain,
                  size: GeneratedCatchSizeTokens.controlMd,
                ),
            ],
          ),
        ),
        CatchTopBarVariant.tool ||
        CatchTopBarVariant.subject ||
        CatchTopBarVariant.live => ConstrainedBox(
          constraints: rowHeight,
          child: Row(
            spacing: CatchSpacing.s3,
            children: [
              outlinedBack ??
                  SizedBox(
                    width: CatchIconAction.targetExtentFor(
                      GeneratedCatchSizeTokens.controlMd,
                    ),
                  ),
              Expanded(
                child: AnimatedOpacity(
                  opacity: titlesHidden ? 0 : 1,
                  duration: CatchMotion.quick,
                  child: ExcludeSemantics(
                    excluding: titlesHidden,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: CatchSpacing.micro2,
                      children: [
                        if (variant != CatchTopBarVariant.live) ?kickerText,
                        ?titleText,
                        if (variant == CatchTopBarVariant.live) ?kickerText,
                      ],
                    ),
                  ),
                ),
              ),
              ?trailingRow,
            ],
          ),
        ),
      };
    }

    // A wide row's titles split their leading evenly, as on the design
    // canvas, whatever their ancestors set, so bars in neighbouring panes
    // match. Compact bars keep what they inherit.
    return DefaultTextStyle.merge(
      style: TextStyle(
        leadingDistribution: wide ? TextLeadingDistribution.even : null,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(color: transparent ? null : tokens.ground),
        position: DecorationPosition.background,
        child: DecoratedBox(
          // The hairline paints inside the bar, so it never moves the body.
          decoration: BoxDecoration(
            border: scrolled
                ? Border(bottom: BorderSide(color: tokens.line))
                : const Border(),
          ),
          position: DecorationPosition.foreground,
          child: navigation == null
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
                        CatchSpacing.s3,
                      ),
                      child: navigation,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
