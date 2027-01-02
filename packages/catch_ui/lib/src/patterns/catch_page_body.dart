import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_interaction_plane_scope.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_page_body_gap.dart';
import 'package:catch_ui/src/patterns/catch_page_body_size.dart';
import 'package:catch_ui/src/patterns/catch_page_tabs_scope.dart';
import 'package:catch_ui/src/patterns/catch_pane_layout.dart';
import 'package:catch_ui/src/patterns/catch_reading_lane_layout.dart';
import 'package:catch_ui/src/primitives/catch_sections_layout.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:flutter/widgets.dart';

/// Page insets and field paint geometry, with inset, sections and screen recipes.
///
/// Use one semantic body owner at each page boundary. Nested component content
/// keeps its own geometry. A page body never scrolls: its screen frame
/// scrolls it, or a [CatchPane] does where the frame holds panes, and that
/// scroll ends it clear of the bar.
class CatchPageBody extends StatelessWidget {
  const CatchPageBody({
    super.key,
    required Widget child,
    EdgeInsetsGeometry padding = CatchInsets.pageBody,
  }) : _inset = (child: child, padding: padding),
       _sections = null,
       _screen = null;

  /// A page as the list of its sections, which it spaces itself: 28 apart on a
  /// phone and 40 on a wider window. A section that draws nothing leaves no
  /// gap, and no caller sets one. What belongs together goes in one section.
  ///
  /// From 960 px [aside] stands beside the [children] in a 360 px column, and the
  /// two columns keep the phone's rhythm; under that it follows them, unless
  /// [stacked] lists the whole page in another order. So a page never asks how
  /// wide it is. [lane] caps a page of reading or a form at the 600 reading
  /// lane.
  const CatchPageBody.sections(
    List<Widget> children, {
    super.key,
    List<Widget> aside = const [],
    List<Widget>? stacked,
    CatchPageBodySize lane = CatchPageBodySize.full,
  }) : _inset = null,
       _sections = (children: children, aside: aside, stacked: stacked),
       _screen = (
         child: null,
         children: null,
         gap: CatchPageBodyGap.section,
         lane: lane,
         gutter: true,
         pt: null,
         pb: null,
       );

  /// The system ScreenBody. Pass one [child], or put the sections straight in
  /// [children] and the body spaces them by [gap]: the system's rhythm,
  /// section (28 on compact, 40 wider), tight (16) or none. A single [child]
  /// owns its own spacing, so [gap] applies only to [children].
  ///
  /// The gutters follow the size class of the root: 20 on compact, 32 on
  /// medium and 48 on expanded. Set [lane] to [CatchPageBodySize.reading] for
  /// reading and forms: the content is capped at the 600 reading lane and
  /// centred once the window is wider.
  const CatchPageBody.screen({
    super.key,
    Widget? child,
    List<Widget>? children,
    CatchPageBodyGap gap = CatchPageBodyGap.section,
    CatchPageBodySize lane = CatchPageBodySize.full,
    bool gutter = true,
    double? pt,
    double? pb,
  }) : assert(
         (child == null) != (children == null),
         'CatchPageBody.screen takes a child or children, not both.',
       ),
       _inset = null,
       _sections = null,
       _screen = (
         child: child,
         children: children,
         gap: gap,
         lane: lane,
         gutter: gutter,
         pt: pt,
         pb: pb,
       );

  final ({Widget child, EdgeInsetsGeometry padding})? _inset;
  final ({List<Widget> children, List<Widget> aside, List<Widget>? stacked})?
  _sections;
  final ({
    Widget? child,
    List<Widget>? children,
    CatchPageBodyGap gap,
    CatchPageBodySize lane,
    bool gutter,
    double? pt,
    double? pb,
  })?
  _screen;

  /// The width from which a page's second column stands beside the first.
  static const _twoColumns = CatchPaneLayoutMode.feed;

  @override
  Widget build(BuildContext context) {
    final screen = _screen;
    if (screen != null) {
      final sections = _sections;
      final horizontal = screen.gutter
          ? CatchRootScope.gutterOf(context)
          : CatchSpacing.s0;
      final padding = EdgeInsets.fromLTRB(
        horizontal,
        screen.pt ?? topOf(context),
        horizontal,
        screen.pb ?? CatchSpacing.screenPb,
      );
      Widget content = SizedBox(
        width: double.infinity,
        child: sections == null
            ? screen.child ??
                  CatchStack(
                    gap: switch (screen.gap) {
                      CatchPageBodyGap.section => CatchStackGap.section,
                      CatchPageBodyGap.tight => CatchStackGap.g16,
                      CatchPageBodyGap.none => CatchStackGap.none,
                    },
                    children: screen.children!,
                  )
            : sections.aside.isEmpty && sections.stacked == null
            ? CatchSectionsLayout(children: sections.children)
            : LayoutBuilder(
                builder: (context, constraints) {
                  // The page's own width, its side margins included.
                  final width = constraints.maxWidth + padding.horizontal;
                  if (!hasAsideAt(width)) {
                    return CatchSectionsLayout(
                      children:
                          sections.stacked ??
                          [...sections.children, ...sections.aside],
                    );
                  }
                  if (sections.aside.isEmpty) {
                    return CatchSectionsLayout(children: sections.children);
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: CatchSpacing.s10,
                    children: [
                      Expanded(
                        child: CatchSectionsLayout.column(
                          children: sections.children,
                        ),
                      ),
                      SizedBox(
                        width: CatchPaneLayout.secondPaneWidthOf(_twoColumns),
                        child: CatchSectionsLayout.column(
                          children: sections.aside,
                        ),
                      ),
                    ],
                  );
                },
              ),
      );
      if (screen.lane == CatchPageBodySize.reading) {
        content = CatchReadingLaneLayout(child: content);
      }
      return Padding(
        padding: padding,
        child: CatchFieldInteractionPlaneScope.fromPadding(
          context: context,
          padding: padding,
          child: content,
        ),
      );
    }
    final inset = _inset!;
    final given = inset.padding;
    // The page's sides are as wide as its window asks.
    final gutter = CatchRootScope.gutterOf(context);
    final padding =
        given is EdgeInsets &&
            given.left == CatchSpacing.screenPx &&
            given.right == CatchSpacing.screenPx
        ? given.copyWith(
            left: gutter,
            top: given == CatchInsets.pageBody ? topOf(context) : null,
            right: gutter,
          )
        : given;
    return Padding(
      padding: padding,
      child: CatchFieldInteractionPlaneScope.fromPadding(
        context: context,
        padding: padding,
        child: inset.child,
      ),
    );
  }

  /// Whether a page this wide, side margins included, stands its aside beside
  /// the rest. A screen asks when something moves there from elsewhere, such
  /// as a booking from the dock.
  static bool hasAsideAt(double width) =>
      width >= CatchPaneLayout.splitWidthOf(_twoColumns);

  /// The room above the first thing on the page. On a Host phone the clear
  /// space inside the bar (8 under its title) or the view switcher (12 under
  /// its pill) counts toward it, so content starts 16 below what is seen.
  static double topOf(BuildContext context) {
    if (CatchRootScope.registerOf(context) != CatchRegister.quiet ||
        CatchRootScope.sizeClassOf(context) != CatchWindowSize.compact) {
      return CatchSpacing.screenPt;
    }
    return CatchPageTabsScope.of(context) ? CatchSpacing.s1 : CatchSpacing.s2;
  }
}
