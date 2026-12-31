// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_ui/src/components/catch_field_visibility_scope.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:material_ui/material_ui.dart';

/// The page scroll of a screen frame: [CatchScreen] and each view of a
/// [CatchViewScreen] scroll their body through it, and nothing else creates
/// a page's vertical scroll.
///
/// It is the primary scroll view, so a tap on the iOS status bar scrolls it
/// to the top, and a drag dismisses the keyboard. The body ends clear of
/// whatever covers the bottom edge
/// (`CatchTabViewportScope.scrollTerminalClearanceOf`). Short content is held
/// open to the visible height above that clearance, so a page's sole empty
/// state centers without the page scrolling. With [fill] the body is laid out
/// at least that tall, measured for its intrinsic height, so a column inside
/// can share the height with Expanded and Spacer (a form pinned to the
/// bottom); it then must not hold a LayoutBuilder or a lazy list.
class CatchScreenBodyViewport extends StatelessWidget {
  const CatchScreenBodyViewport({
    super.key,
    required this.child,
    this.fill = false,
    this.onRefresh,
  });

  final bool fill;

  /// See `CatchScreen.onRefresh`.
  final Future<void> Function()? onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onRefresh = this.onRefresh;
    final clearance = CatchTabViewportScope.scrollTerminalClearanceOf(context);
    // A page shorter than the screen still takes the pull.
    final physics = onRefresh == null
        ? null
        : const AlwaysScrollableScrollPhysics();
    final scrolled = fill
        ? CustomScrollView(
            primary: true,
            physics: physics,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.only(bottom: clearance),
                  child: child,
                ),
              ),
            ],
          )
        : LayoutBuilder(
            builder: (context, viewport) => SingleChildScrollView(
              primary: true,
              physics: physics,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(bottom: clearance),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: viewport.hasBoundedHeight
                      ? math.max(0, viewport.maxHeight - clearance)
                      : 0,
                ),
                child: child,
              ),
            ),
          );
    return onRefresh == null
        ? scrolled
        : RefreshIndicator.adaptive(onRefresh: onRefresh, child: scrolled);
  }
}

/// What covers the bottom of a screen frame's body, for everything in it
/// that ends a scroll or places an overlay. With a dock it is [covered]: the
/// dock over the body's end, its fade and the shell's bar or device inset the
/// dock stands clear of, or zero for a dock below the body. Without one
/// ([covered] null) it is what the shell and the device report. An opening
/// field and a focused input reveal themselves above the same obstruction.
///
/// It is always in the frame and only its data changes, so a dock coming or
/// going never changes the body's ancestry or loses its state.
class CatchScreenBodyInset extends StatelessWidget {
  const CatchScreenBodyInset({
    super.key,
    required this.covered,
    required this.child,
  });

  final double? covered;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<CatchTabViewportScope>();
    final media = MediaQuery.of(context);
    final covered = this.covered;
    final bottomOverlayInset = covered ?? scope?.bottomOverlayInset ?? 0;
    return MediaQuery(
      data: covered != null ? media.removePadding(removeBottom: true) : media,
      child: CatchTabViewportScope(
        index: scope?.index ?? 0,
        bottomOverlayInset: bottomOverlayInset,
        bottomBarPlacement: covered != null
            ? CatchTabViewportScopePlacement.floating
            : scope?.bottomBarPlacement ?? CatchTabViewportScopePlacement.none,
        child: CatchFieldVisibilityScope(
          bottomObstruction: bottomOverlayInset,
          child: child,
        ),
      ),
    );
  }
}
