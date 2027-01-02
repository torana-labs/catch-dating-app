import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_action_row.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_dock_action.dart';
import 'package:catch_ui/src/components/catch_section_action.dart';
import 'package:catch_ui/src/components/catch_sheet_header.dart';
import 'package:catch_ui/src/components/catch_sheet_layout.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_theme.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_overlay_scope.dart';
import 'package:catch_ui/src/primitives/catch_sections_layout.dart';
import 'package:catch_ui/src/primitives/catch_sheet_drag_indicator.dart';
import 'package:catch_ui/src/primitives/catch_sheet_scope.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a [CatchSheet] over the page. How it looks, its corners, handle and
/// barrier included, is the kit's and the same for every sheet.
Future<T?> showCatchBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = true,
  bool useRootNavigator = true,
  bool isDismissible = true,
  bool enableDrag = true,
  RouteSettings? routeSettings,
}) {
  return showModalBottomSheet<T>(
    context: context,
    builder: builder,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    useRootNavigator: useRootNavigator,
    // The sheet draws its own ground and shadow.
    backgroundColor: Colors.transparent,
    elevation: 0,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    routeSettings: routeSettings,
    // The SDK's sheet fell back to black54 when no theme set a barrier;
    // material_ui's Material 3 default is a lighter scrim. Keep Catch's.
    barrierColor: CatchTokens.editorialBlack.withValues(
      alpha: CatchOpacity.sheetBarrier,
    ),
  );
}

/// A contained sheet's fill: the ground, or [success] green when the sheet
/// itself says it worked (a guest checked in).
enum CatchSheetTone { standard, success }

/// A short task over the screen it belongs to.
///
/// A sheet is a small page: its title, its sections and the button that ends
/// it. It is as tall as it needs to be, up to 90% of the screen. Then the rest
/// scrolls and the button stays in view.
class CatchSheet extends StatelessWidget {
  /// A sheet as the list of its sections and the buttons that end it.
  ///
  /// It spaces the sections itself, the way `CatchPageBody.sections` spaces a
  /// page's: 28 apart, and one that draws nothing leaves no gap. What belongs
  /// together goes in one section.
  ///
  /// The [primary] button fills the row. Beside it a [secondary] is text at
  /// the start edge. A sheet that saves as you go has only a secondary, such
  /// as Done. What went wrong with either ([error]) stands above them. While
  /// one of them loads, the rest keeps its look and takes no taps, so a screen
  /// switches nothing off by hand.
  ///
  /// It also works as a `CatchScreen`'s overlay: there it dims the page and
  /// stands on its bottom edge, as on a route.
  const CatchSheet.sections(
    List<Widget> children, {
    super.key,
    required String this.title,
    this.subtitle,
    this.action,
    this.primary,
    this.secondary,
    this.error,
  }) : _sections = children,
       child = null,
       trailing = null,
       footer = null,
       glyph = null,
       badge = null,
       badgeTone = CatchBadgeTone.neutral,
       kicker = null,
       tone = CatchSheetTone.standard,
       scrim = true,
       overMap = false,
       _contained = false,
       _page = false;

  /// A sheet whose screen spaces its parts and draws its buttons by hand.
  /// [CatchSheet.sections] replaces it.
  const CatchSheet.standard({
    super.key,
    required Widget this.child,
    this.title,
    this.subtitle,
    this.footer,
    this.glyph,
    this.badge,
    this.badgeTone = CatchBadgeTone.neutral,
  }) : trailing = null,
       _sections = null,
       action = null,
       primary = null,
       secondary = null,
       error = null,
       kicker = null,
       tone = CatchSheetTone.standard,
       scrim = true,
       overMap = false,
       _contained = false,
       _page = false;

  /// The system Sheet drawn in place at the foot of its screen (the screen's
  /// overlay slot) rather than pushed as a route: a [kicker] over a
  /// [title], the [child] and a [footer] (usually one primary button). With
  /// [scrim] it dims the screen and docks to the bottom edge with a grabber;
  /// without one it floats 8 px in from the edges and the screen behind stays
  /// usable, as a scan result does. [tone] success fills it green, in day
  /// colours on any theme. [overMap] is for a sheet floating over a map.
  const CatchSheet.contained({
    super.key,
    required Widget this.child,
    this.title,
    this.kicker,
    this.footer,
    this.tone = CatchSheetTone.standard,
    this.scrim = true,
    this.overMap = false,
  }) : _sections = null,
       action = null,
       primary = null,
       secondary = null,
       error = null,
       subtitle = null,
       glyph = null,
       badge = null,
       badgeTone = CatchBadgeTone.neutral,
       trailing = null,
       _contained = true,
       _page = false;

  /// A tall sheet on the screen's ground for a whole record that scrolls
  /// itself, such as a profile: a grabber over the [title] and its
  /// [trailing] action, the [child] filling the height between, and the
  /// [footer] pinned above the bottom safe area. The [child] owns its
  /// scrolling.
  const CatchSheet.page({
    super.key,
    required String this.title,
    required Widget this.child,
    this.trailing,
    this.footer,
  }) : _sections = null,
       action = null,
       primary = null,
       secondary = null,
       error = null,
       subtitle = null,
       glyph = null,
       badge = null,
       badgeTone = CatchBadgeTone.neutral,
       kicker = null,
       tone = CatchSheetTone.standard,
       scrim = true,
       overMap = false,
       _contained = false,
       _page = true;

  /// Contained only: the line over the title, such as "Checked in".
  final String? kicker;
  final CatchSheetTone tone;

  /// Contained only: dims the screen and docks to the edge.
  final bool scrim;

  /// Contained only: the sheet floats over a map, so at night it takes the
  /// ground that a map's pins and controls take, not the lifted tile, which
  /// nearly matches the map's own colour.
  final bool overMap;
  final bool _contained;
  final bool _page;

  /// How much of the screen a page sheet covers.
  static const double _pageHeightFraction = 0.94;

  final List<Widget>? _sections;
  final String? title;
  final String? subtitle;

  /// The link at the title's end, such as "Reset all", or a short fact.
  final CatchSectionAction? action;

  /// What the sheet is for, such as Save.
  final CatchDockAction? primary;

  /// The other way out: Cancel, Remove (with `destructive`), or Done where
  /// there is nothing to save.
  final CatchDockAction? secondary;

  /// What went wrong, in a sentence that says what to do next.
  final String? error;

  /// The content of every sheet but [CatchSheet.sections].
  final Widget? child;
  final Widget? footer;
  final IconData? glyph;
  final String? badge;
  final CatchBadgeTone badgeTone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    if (_contained) return _containedSheet(context);
    if (_page) {
      final footer = this.footer;
      final trailing = this.trailing;
      return FractionallySizedBox(
        heightFactor: _pageHeightFraction,
        child: ClipRRect(
          borderRadius: CatchSheetLayout.corners,
          child: ColoredBox(
            color: CatchTokens.of(context).ground,
            child: Column(
              children: [
                Padding(
                  padding: CatchInsets.pageHorizontal.copyWith(
                    top: CatchSpacing.s2,
                    bottom: CatchSpacing.s2,
                  ),
                  child: Column(
                    children: [
                      const CatchSheetDragIndicator(),
                      gapH8,
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: CatchText(
                                title!,
                                variant: CatchTextVariant.titleBar,
                                tone: CatchTextTone.primary,
                              ),
                            ),
                          ),
                          ?trailing,
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(child: child!),
                if (footer != null)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: CatchInsets.pageBody.copyWith(
                        top: CatchSpacing.s2,
                      ),
                      child: Align(
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: GeneratedCatchLayoutTokens.paneLane,
                          ),
                          child: footer,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final sections = _sections;
    if (sections != null) {
      final sheet = CatchSheetLayout(
        busy: CatchActionRow.isBusy(primary, secondary),
        header: CatchSheetHeader(
          title: title,
          subtitle: subtitle,
          action: action,
        ),
        error: error,
        footer: primary == null && secondary == null
            ? null
            : CatchActionRow(primary: primary, secondary: secondary),
        child: CatchSectionsLayout.column(children: sections),
      );
      if (!CatchOverlayScope.of(context)) return sheet;
      // A route dims the page, holds the sheet to the bottom edge and names
      // it to a screen reader. In its page's overlay the sheet does all three.
      return Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(color: CatchTokens.of(context).scrim),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: title,
              child: sheet,
            ),
          ),
        ],
      );
    }
    final badge = this.badge;
    final end = badge == null || badge.isEmpty
        ? null
        : CatchBadge(label: badge, tone: badgeTone);
    final glyph = this.glyph;
    final hasHeader =
        (title?.isNotEmpty ?? false) || glyph != null || end != null;
    return CatchSheetLayout(
      header: !hasHeader
          ? null
          : glyph == null
          ? CatchSheetHeader(title: title, subtitle: subtitle, trailing: end)
          : CatchSheetHeader.branded(
              glyph: glyph,
              title: title,
              subtitle: subtitle,
              trailing: end,
            ),
      footer: footer,
      child: child!,
    );
  }

  Widget _containedSheet(BuildContext context) {
    final success = tone == CatchSheetTone.success;
    final ground = CatchRootScope.groundOf(context);
    final t = success ? CatchTokens.light : CatchTokens.of(context);
    final brightness = success
        ? Brightness.light
        : Theme.of(context).brightness;
    final fill = success
        ? t.formatCourts
        : ground.isNight && !overMap
        ? t.tile
        : t.ground;
    final bottomInset = MediaQuery.maybeOf(context)?.viewPadding.bottom ?? 0.0;
    final title = this.title;
    final kicker = this.kicker;
    final footer = this.footer;
    final radius = scrim
        ? CatchSheetLayout.corners
        : BorderRadius.circular(CatchRadius.xl);
    Widget panel = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        boxShadow: scrim
            ? CatchElevation.sheet(brightness)
            : CatchElevation.dialog(brightness),
      ),
      child: Padding(
        // A panel that floats has the same room on all four sides. One that
        // stands on the edge starts with its grabber, as every sheet does.
        padding: scrim
            ? EdgeInsets.fromLTRB(
                CatchLayout.sheetHorizontalPadding,
                CatchLayout.sheetTopPadding,
                CatchLayout.sheetHorizontalPadding,
                CatchSheetLayout.bottomPadding(bottomInset),
              )
            : const EdgeInsets.all(CatchLayout.sheetHorizontalPadding),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: success ? CatchTokens.editorialBlack : t.ink),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: CatchLayout.sheetHeaderBodyGap,
            children: [
              if (scrim) const CatchSheetDragIndicator(),
              if (title != null || kicker != null)
                Semantics(
                  header: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: CatchSpacing.s1,
                    children: [
                      if (kicker != null)
                        CatchText(
                          kicker,
                          variant: CatchTextVariant.labelKicker,
                          tone: success
                              ? CatchTextTone.inherit
                              : CatchTextTone.secondary,
                        ),
                      // A green sheet is a spotlight: who just checked in is
                      // the thing itself, so the name is large.
                      if (title != null)
                        CatchText(
                          title,
                          variant: success
                              ? CatchTextVariant.displaySm
                              : CatchTextVariant.titleBar,
                        ),
                    ],
                  ),
                ),
              // Taller than the screen, the middle scrolls between them.
              Flexible(
                child: SingleChildScrollView(
                  key: const ValueKey('catch-sheet-scroll'),
                  child: RepaintBoundary(child: child),
                ),
              ),
              ?footer,
            ],
          ),
        ),
      ),
    );
    final scope = CatchRootScope.maybeOf(context);
    if (!success && !overMap && ground.isNight && scope != null) {
      panel = CatchRootScope(
        data: CatchRootScopeData(
          theme: scope.theme,
          sizeClass: scope.sizeClass,
          format: scope.format,
          register: scope.register,
          ground: CatchGround.nightTile,
          reducedMotion: scope.reducedMotion,
        ),
        child: panel,
      );
    }
    if (success) {
      panel = Theme(
        data: CatchTheme.light,
        child: CatchRootScope(
          data: CatchRootScopeData(
            theme: CatchThemeMode.day,
            sizeClass: CatchRootScope.sizeClassOf(context),
            register: CatchRootScope.registerOf(context),
            ground: CatchGround.colour,
          ),
          child: panel,
        ),
      );
    }
    panel = CatchSheetScope(child: panel);
    final sheet = Semantics(
      scopesRoute: scrim,
      namesRoute: scrim,
      explicitChildNodes: true,
      label: title,
      child: scrim
          ? panel
          : Padding(
              padding: EdgeInsets.fromLTRB(
                CatchSpacing.s2,
                0,
                CatchSpacing.s2,
                CatchSpacing.s2 + bottomInset,
              ),
              child: panel,
            ),
    );
    if (!scrim) return Align(alignment: Alignment.bottomCenter, child: sheet);
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(color: CatchTokens.of(context).scrim),
        ),
        Align(alignment: Alignment.bottomCenter, child: sheet),
      ],
    );
  }
}
