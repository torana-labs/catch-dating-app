import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_interaction_plane_scope.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_page_body_gap.dart';
import 'package:catch_ui/src/patterns/catch_page_body_size.dart';
import 'package:catch_ui/src/patterns/catch_page_tabs_scope.dart';
import 'package:catch_ui/src/patterns/catch_pane_layout.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:flutter/widgets.dart';

/// Page insets and field paint geometry, with inset, form and screen recipes.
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
       _screen = null;

  const CatchPageBody.formStep({
    super.key,
    required Widget child,
    EdgeInsetsGeometry padding = CatchInsets.formStepBody,
  }) : _inset = (child: child, padding: padding),
       _screen = null;

  /// The system ScreenBody. Pass one [child], or put the sections straight in
  /// [children] and the body spaces them by [gap]: the system's rhythm,
  /// section (28 on compact, 40 wider), tight (16) or none. A single [child]
  /// owns its own spacing, so [gap] applies only to [children].
  ///
  /// The gutters follow the size class of the root: 20 on compact, 32 on
  /// medium and 48 on expanded. Set [lane] to [CatchPageBodySize.reading] for
  /// reading and forms: the content is capped at the 600 reading lane and
  /// centred once the window is wider.
  ///
  /// [body] goes under [children], in the middle of the room they leave: the
  /// message of an empty page that keeps its search field or tabs.
  const CatchPageBody.screen({
    super.key,
    Widget? child,
    List<Widget>? children,
    Widget? body,
    CatchPageBodyGap gap = CatchPageBodyGap.section,
    CatchPageBodySize lane = CatchPageBodySize.full,
    bool gutter = true,
    double? pt,
    double? pb,
    EdgeInsetsGeometry? padding,
  }) : assert(
         (child == null) != (children == null),
         'CatchPageBody.screen takes a child or children, not both.',
       ),
       assert(body == null || children != null, 'body goes under children.'),
       _inset = null,
       _screen = (
         child: child,
         children: children,
         body: body,
         gap: gap,
         lane: lane,
         gutter: gutter,
         pt: pt,
         pb: pb,
         padding: padding,
       );

  final ({Widget child, EdgeInsetsGeometry padding})? _inset;
  final ({
    Widget? child,
    List<Widget>? children,
    Widget? body,
    CatchPageBodyGap gap,
    CatchPageBodySize lane,
    bool gutter,
    double? pt,
    double? pb,
    EdgeInsetsGeometry? padding,
  })?
  _screen;

  @override
  Widget build(BuildContext context) {
    final screen = _screen;
    if (screen != null) {
      final horizontal = screen.gutter
          ? _gutter(CatchRootScope.sizeClassOf(context))
          : CatchSpacing.s0;
      final padding =
          screen.padding ??
          EdgeInsets.fromLTRB(
            horizontal,
            screen.pt ?? _top(context),
            horizontal,
            screen.pb ?? CatchSpacing.screenPb,
          );
      final stack = screen.children == null
          ? null
          : CatchStack(
              gap: switch (screen.gap) {
                CatchPageBodyGap.section => CatchStackGap.section,
                CatchPageBodyGap.tight => CatchStackGap.g16,
                CatchPageBodyGap.none => CatchStackGap.none,
              },
              children: screen.children!,
            );
      Widget content = SizedBox(
        width: double.infinity,
        child:
            screen.child ??
            (screen.body == null
                ? stack
                // The page holds this open to its height, so the space left
                // over splits evenly above and below the message.
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [stack!, screen.body!, const SizedBox.shrink()],
                  )),
      );
      if (screen.lane == CatchPageBodySize.reading) {
        // The lane keeps the height the page holds open, so a lone message
        // centers in it as it does on a full page.
        content = ConstraintsTransformBox(
          alignment: AlignmentDirectional.topCenter,
          constraintsTransform: (constraints) => constraints.copyWith(
            minWidth: 0,
            maxWidth: math.min(
              constraints.maxWidth,
              GeneratedCatchLayoutTokens.paneLane,
            ),
          ),
          child: content,
        );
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
    final padding = inset.padding == CatchInsets.pageBody
        ? CatchInsets.pageBody.copyWith(top: _top(context))
        : inset.padding;
    return Padding(
      padding: padding,
      child: CatchFieldInteractionPlaneScope.fromPadding(
        context: context,
        padding: padding,
        child: inset.child,
      ),
    );
  }

  /// The room above the first thing on the page. On a Host phone the clear
  /// space inside the bar (8 under its title) or the view switcher (12 under
  /// its pill) counts toward it, so content starts 16 below what is seen.
  static double _top(BuildContext context) {
    if (CatchRootScope.registerOf(context) != CatchRegister.quiet ||
        CatchRootScope.sizeClassOf(context) != CatchWindowSize.compact) {
      return CatchSpacing.screenPt;
    }
    return CatchPageTabsScope.of(context) ? CatchSpacing.s1 : CatchSpacing.s2;
  }

  /// The system gutter for a size class, as the top bar and dock use it.
  static double _gutter(CatchWindowSize sizeClass) => switch (sizeClass) {
    CatchWindowSize.compact => GeneratedCatchLayoutTokens.gutterCompact,
    CatchWindowSize.medium => GeneratedCatchLayoutTokens.gutterMedium,
    CatchWindowSize.expanded => GeneratedCatchLayoutTokens.gutterExpanded,
  };
}
