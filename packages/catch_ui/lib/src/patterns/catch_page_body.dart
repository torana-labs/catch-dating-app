import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_interaction_plane_scope.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_page_body_gap.dart';
import 'package:catch_ui/src/patterns/catch_page_body_mode.dart';
import 'package:catch_ui/src/patterns/catch_page_body_size.dart';
import 'package:catch_ui/src/patterns/catch_page_body_variant.dart';
import 'package:catch_ui/src/patterns/catch_scroll_view.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:catch_ui/src/patterns/catch_viewport.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:flutter/widgets.dart';

/// Page insets and field paint geometry, with form, screen and sliver recipes.
///
/// Use one semantic body owner at each page boundary. Nested component content
/// keeps its own geometry; terminal shell clearance belongs to the scroll
/// owner. The screen recipe's scrolling variant is one (until the screen
/// frame takes every page scroll), so it ends below its bottom inset with
/// `CatchTabViewportScope.scrollTerminalClearanceOf`.
class CatchPageBody extends StatelessWidget {
  const CatchPageBody({
    super.key,
    required Widget child,
    EdgeInsetsGeometry padding = CatchInsets.pageBody,
  }) : _inset = (child: child, padding: padding, sliver: false),
       _screen = null,
       _slivers = null;

  const CatchPageBody.formStep({
    super.key,
    required Widget child,
    EdgeInsetsGeometry padding = CatchInsets.formStepBody,
  }) : _inset = (child: child, padding: padding, sliver: false),
       _screen = null,
       _slivers = null;

  const CatchPageBody.sliver({
    super.key,
    required Widget child,
    EdgeInsetsGeometry padding = CatchInsets.pageBody,
  }) : _inset = (child: child, padding: padding, sliver: true),
       _screen = null,
       _slivers = null;

  const CatchPageBody.slivers({
    super.key,
    required CatchPageBodyMode mode,
    required List<Widget> children,
    bool constrainToContentWidth = false,
    double maxContentExtent = CatchLayout.screenPageMaxExtent,
  }) : assert(maxContentExtent > 0),
       _inset = null,
       _screen = null,
       _slivers = (
         mode: mode,
         children: children,
         constrainToContentWidth: constrainToContentWidth,
         maxContentExtent: maxContentExtent,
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
    EdgeInsetsGeometry? padding,
    CatchPageBodyVariant variant = CatchPageBodyVariant.scrolling,
    ScrollController? controller,
    ScrollPhysics? physics,
    bool? primary,
    ScrollViewKeyboardDismissBehavior keyboardDismissBehavior =
        ScrollViewKeyboardDismissBehavior.onDrag,
    Clip clipBehavior = Clip.hardEdge,
  }) : assert(
         (child == null) != (children == null),
         'CatchPageBody.screen takes a child or children, not both.',
       ),
       _inset = null,
       _slivers = null,
       _screen = (
         child: child,
         children: children,
         gap: gap,
         lane: lane,
         gutter: gutter,
         pt: pt,
         pb: pb,
         padding: padding,
         variant: variant,
         controller: controller,
         physics: physics,
         primary: primary,
         keyboardDismissBehavior: keyboardDismissBehavior,
         clipBehavior: clipBehavior,
       );

  final ({Widget child, EdgeInsetsGeometry padding, bool sliver})? _inset;
  final ({
    CatchPageBodyMode mode,
    List<Widget> children,
    bool constrainToContentWidth,
    double maxContentExtent,
  })?
  _slivers;
  final ({
    Widget? child,
    List<Widget>? children,
    CatchPageBodyGap gap,
    CatchPageBodySize lane,
    bool gutter,
    double? pt,
    double? pb,
    EdgeInsetsGeometry? padding,
    CatchPageBodyVariant variant,
    ScrollController? controller,
    ScrollPhysics? physics,
    bool? primary,
    ScrollViewKeyboardDismissBehavior keyboardDismissBehavior,
    Clip clipBehavior,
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
      final body = Padding(
        padding: padding,
        child: CatchFieldInteractionPlaneScope.fromPadding(
          context: context,
          padding: padding,
          child: content,
        ),
      );
      if (screen.variant == CatchPageBodyVariant.fixed) return body;
      return CatchScrollView(
        padding: EdgeInsets.only(
          bottom: CatchTabViewportScope.scrollTerminalClearanceOf(context),
        ),
        controller: screen.controller,
        physics: screen.physics,
        primary: screen.primary,
        keyboardDismissBehavior: screen.keyboardDismissBehavior,
        clipBehavior: screen.clipBehavior,
        child: body,
      );
    }
    final slivers = _slivers;
    if (slivers != null) {
      assert(
        slivers.children.isNotEmpty,
        'CatchPageBody.slivers requires at least one sliver.',
      );
      Widget body = SliverMainAxisGroup(slivers: slivers.children);
      if (slivers.mode == CatchPageBodyMode.standard) {
        final padding = CatchInsets.pageBody.copyWith(bottom: 0);
        body = SliverPadding(
          padding: padding,
          sliver: CatchFieldInteractionPlaneScope.fromPadding(
            context: context,
            padding: padding,
            child: body,
          ),
        );
      }
      if (slivers.constrainToContentWidth) {
        body = CatchViewport.sliverLane(
          maxExtent: slivers.maxContentExtent,
          child: body,
        );
      }
      return body;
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
