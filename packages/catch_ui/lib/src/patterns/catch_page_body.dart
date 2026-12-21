import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_interaction_plane_scope.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_page_body_gap.dart';
import 'package:catch_ui/src/patterns/catch_page_body_size.dart';
import 'package:catch_ui/src/patterns/catch_page_body_variant.dart';
import 'package:catch_ui/src/patterns/catch_pane_layout.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:flutter/widgets.dart';

/// Page insets and field paint geometry, with inset, form, sliver and screen
/// recipes.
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
  }) : _inset = (child: child, padding: padding, sliver: false),
       _screen = null;

  const CatchPageBody.formStep({
    super.key,
    required Widget child,
    EdgeInsetsGeometry padding = CatchInsets.formStepBody,
  }) : _inset = (child: child, padding: padding, sliver: false),
       _screen = null;

  const CatchPageBody.sliver({
    super.key,
    required Widget child,
    EdgeInsetsGeometry padding = CatchInsets.pageBody,
  }) : _inset = (child: child, padding: padding, sliver: true),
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
  const CatchPageBody.screen({
    super.key,
    Widget? child,
    List<Widget>? children,
    CatchPageBodyGap gap = CatchPageBodyGap.section,
    CatchPageBodySize lane = CatchPageBodySize.full,
    bool gutter = true,
    double? pt,
    double? pb,
    EdgeInsetsGeometry? padding,
    // Has no effect: a page body never scrolls. It goes once its last caller
    // drops it.
    CatchPageBodyVariant? variant,
  }) : assert(
         (child == null) != (children == null),
         'CatchPageBody.screen takes a child or children, not both.',
       ),
       _inset = null,
       _screen = (
         child: child,
         children: children,
         gap: gap,
         lane: lane,
         gutter: gutter,
         pt: pt,
         pb: pb,
         padding: padding,
       );

  final ({Widget child, EdgeInsetsGeometry padding, bool sliver})? _inset;
  final ({
    Widget? child,
    List<Widget>? children,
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
            screen.pt ?? CatchSpacing.screenPt,
            horizontal,
            screen.pb ?? CatchSpacing.screenPb,
          );
      Widget content = SizedBox(
        width: double.infinity,
        child:
            screen.child ??
            CatchStack(
              gap: switch (screen.gap) {
                CatchPageBodyGap.section => CatchStackGap.section,
                CatchPageBodyGap.tight => CatchStackGap.g16,
                CatchPageBodyGap.none => CatchStackGap.none,
              },
              children: screen.children!,
            ),
      );
      if (screen.lane == CatchPageBodySize.reading) {
        content = Align(
          alignment: AlignmentDirectional.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: GeneratedCatchLayoutTokens.paneLane,
            ),
            child: content,
          ),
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
    final body = CatchFieldInteractionPlaneScope.fromPadding(
      context: context,
      padding: inset.padding,
      child: inset.child,
    );
    return inset.sliver
        ? SliverPadding(padding: inset.padding, sliver: body)
        : Padding(padding: inset.padding, child: body);
  }

  /// The system gutter for a size class, as the top bar and dock use it.
  static double _gutter(CatchWindowSize sizeClass) => switch (sizeClass) {
    CatchWindowSize.compact => GeneratedCatchLayoutTokens.gutterCompact,
    CatchWindowSize.medium => GeneratedCatchLayoutTokens.gutterMedium,
    CatchWindowSize.expanded => GeneratedCatchLayoutTokens.gutterExpanded,
  };
}
