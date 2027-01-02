import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_visibility_scope.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_pane_edge_viewport.dart';
import 'package:catch_ui/src/patterns/catch_reading_lane_layout.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:material_ui/material_ui.dart';

/// The screen patterns shared with `@catch/web-ui`'s CatchPaneLayout and the
/// system's PaneLayout.
enum CatchPaneLayoutMode { listDetail, feed, editor, operations }

/// One layout for workspace screens. It measures its own width, decides the
/// columns for the pattern, and folds the second pane away when there is no
/// room: a list's detail then replaces the main pane while [detailOpen] is
/// true.
///
/// [children] are the main pane, then the detail (listDetail), the aside
/// (feed, operations) or the live preview (editor), as in `@catch/web-ui`'s
/// main, detail and aside. An editor takes a third child, its step list. The
/// widths are the system's: list 360, reading lane 600, preview 320, live pane
/// 360, live cap 1040.
///
/// - editor: the form in the 600 px lane with the 320 px preview on its right
///   and the step list on its left from 920 px; below that the form alone,
///   since the top bar's step carries the position.
/// - operations: the live console capped at 1040 px, with the 360 px live
///   pane beside it from 960 px.
/// - feed: a page that scrolls as one, so both panes take their content's
///   height: the main column and the 360 px side column 40 px apart from
///   960 px (about two to one on a 1440 desktop beside the sidebar), and
///   below that the side column under the main one, 24 px apart.
class CatchPaneLayout extends StatelessWidget {
  const CatchPaneLayout({
    super.key,
    required this.pattern,
    required this.children,
    this.detailOpen = false,
  });

  final CatchPaneLayoutMode pattern;

  /// The main pane, then the optional second pane (and an editor's step
  /// list); later children are ignored.
  final List<Widget> children;

  /// Unsplit listDetail: show the detail instead of the main pane.
  final bool detailOpen;

  /// An editor's step list, the system's default `--pane-steps`.
  static const double editorStepsWidth = CatchLayout.editorStepsWidth;

  /// The narrowest width at which each pattern places its panes side by side.
  static double splitWidthOf(CatchPaneLayoutMode pattern) => switch (pattern) {
    CatchPaneLayoutMode.listDetail => 600,
    CatchPaneLayoutMode.feed => 960,
    // A form of 320 between the steps and the preview. It stands inside the
    // page's own sides, so a window of 1,024 shows all three.
    CatchPaneLayoutMode.editor => 920,
    CatchPaneLayoutMode.operations => 960,
  };

  /// The second pane's width when split.
  static double secondPaneWidthOf(CatchPaneLayoutMode pattern) =>
      switch (pattern) {
        CatchPaneLayoutMode.editor => GeneratedCatchLayoutTokens.panePreview,
        CatchPaneLayoutMode.operations => GeneratedCatchLayoutTokens.paneLive,
        _ => GeneratedCatchLayoutTokens.paneList,
      };

  /// What a pane this [wide] tells what stands in it: it has its own sides.
  static CatchRootScopeData _paneData(BuildContext context, double wide) =>
      CatchRootScope.dataOn(
        context,
        CatchRootScope.groundOf(context),
      ).beside(wide);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final main = children.first;
      if (children.length == 1) {
        return pattern == CatchPaneLayoutMode.operations
            ? Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: GeneratedCatchLayoutTokens.liveCap,
                  ),
                  child: main,
                ),
              )
            : main;
      }
      final second = children[1];
      final split = width >= splitWidthOf(pattern);
      if (pattern == CatchPaneLayoutMode.editor) {
        if (!split) return main;
        final steps = children.length > 2 ? children[2] : null;
        final gap = steps == null ? CatchSpacing.s12 : CatchSpacing.s10;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: gap,
          children: [
            if (steps != null) SizedBox(width: editorStepsWidth, child: steps),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: GeneratedCatchLayoutTokens.paneLane,
                ),
                child: SizedBox(width: double.infinity, child: main),
              ),
            ),
            SizedBox(width: secondPaneWidthOf(pattern), child: second),
          ],
        );
      }
      if (pattern == CatchPaneLayoutMode.feed) {
        if (!split) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CatchSpacing.s6,
            children: [main, second],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: CatchSpacing.s10,
          children: [
            Expanded(child: main),
            SizedBox(width: secondPaneWidthOf(pattern), child: second),
          ],
        );
      }
      if (!split) {
        if (pattern != CatchPaneLayoutMode.listDetail) {
          return ListView(
            padding: EdgeInsets.only(
              bottom: CatchTabViewportScope.scrollTerminalClearanceOf(context),
            ),
            children: [main, second],
          );
        }
        return detailOpen ? second : main;
      }
      final line = BorderSide(color: Theme.of(context).dividerColor);
      if (pattern == CatchPaneLayoutMode.listDetail) {
        final list = secondPaneWidthOf(pattern);
        return PrimaryScrollController.none(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: list,
                child: DecoratedBox(
                  decoration: BoxDecoration(border: Border(right: line)),
                  child: CatchPaneEdgeViewport(
                    start: CatchRootScope.gutterFor(
                      CatchWindowSize.fromWidth(list),
                    ),
                    child: CatchRootScope(
                      data: _paneData(context, list),
                      child: main,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: CatchRootScope(
                  data: _paneData(context, width - list),
                  child: second,
                ),
              ),
            ],
          ),
        );
      }
      return Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: GeneratedCatchLayoutTokens.liveCap,
          ),
          child: PrimaryScrollController.none(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: CatchSpacing.s6,
              children: [
                Expanded(child: main),
                SizedBox(width: secondPaneWidthOf(pattern), child: second),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// One full-height pane of a [CatchPaneLayout] split, such as a list, its
/// detail or a live pane, on a [CatchScreen.fixed] screen: the pane owns its
/// own vertical scroll, so a long list scrolls without moving its detail.
///
/// It ends [child] clear of whatever covers the bottom of the page
/// (`CatchTabViewportScope.scrollTerminalClearanceOf`), as the screen frame
/// ends a page, and holds short content open to the pane's height, so a sole
/// empty state centers. A pane alone on screen (an unsplit layout's one
/// pane, or a fixed screen's loading state) takes the screen's primary
/// scroll, so a tap on the iOS status bar scrolls it to the top; the layout
/// withholds it from panes side by side, so neither claims it. A drag
/// dismisses the keyboard.
///
/// [child] brings its own insets, usually a `CatchPageBody`, which never
/// scrolls itself and takes its sides and its sections' gaps from the pane's
/// width, not the window's. A card that scrolls a page of its own, such as a
/// profile in a stack of cards, is a pane too: pass its [controller] and
/// [physics].
class CatchPane extends StatelessWidget {
  const CatchPane({
    super.key,
    required this.child,
    this.controller,
    this.physics,
  });

  final Widget child;
  final ScrollController? controller;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final clearance = CatchTabViewportScope.scrollTerminalClearanceOf(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        controller: controller,
        physics: physics,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.hasBoundedHeight ? constraints.maxHeight : 0,
            minWidth: constraints.maxWidth,
            maxWidth: constraints.maxWidth,
          ),
          child: Padding(
            padding: EdgeInsets.only(
              top: CatchFieldVisibilityScope.topObstructionOf(context),
              bottom: clearance,
            ),
            child: CatchRootScope(
              data:
                  CatchRootScope.dataOn(
                    context,
                    CatchRootScope.groundOf(context),
                  ).copyWith(
                    paneClass: CatchWindowSize.fromWidth(constraints.maxWidth),
                  ),
              child: CatchReadingLaneScope(
                bodies: null,
                child: RepaintBoundary(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
