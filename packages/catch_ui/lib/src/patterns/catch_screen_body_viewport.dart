// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_visibility_scope.dart';
import 'package:catch_ui/src/patterns/catch_sliver_page_body.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:material_ui/material_ui.dart';

/// The page scroll of a screen frame: [CatchScreen] and each view of a
/// [CatchViewScreen] scroll their body through it, and nothing else creates
/// a page's vertical scroll.
///
/// It is one [CustomScrollView]: the room its bar covers, pinned, then the
/// page's title card, then the body. The bar draws over the page, so the page
/// scrolls under it, and because that room is pinned the viewport itself knows
/// it is covered: an opening field or a focused input is revealed below the
/// bar, never under it.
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
///
/// The card and the body each keep their own layer, so a scroll moves what is
/// painted and paints none of it again.
class CatchScreenBodyViewport extends StatelessWidget {
  const CatchScreenBodyViewport({
    super.key,
    required this.child,
    this.titleCard,
    this.fill = false,
    this.onRefresh,
  });

  /// The page's title card, which scrolls away before the body does.
  final Widget? titleCard;
  final bool fill;

  /// See `CatchScreen.onRefresh`.
  final Future<void> Function()? onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onRefresh = this.onRefresh;
    final clearance = CatchTabViewportScope.scrollTerminalClearanceOf(context);
    final top = CatchFieldVisibilityScope.topObstructionOf(context);
    final scrolled = CustomScrollView(
      primary: true,
      // A page shorter than the screen stays still, which a primary scroll view
      // has to be told; one that refreshes still takes the pull.
      physics: onRefresh == null
          ? const ScrollPhysics()
          : const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        PinnedHeaderSliver(
          key: const ValueKey<String>('catch_screen.top'),
          child: SizedBox(height: top),
        ),
        SliverToBoxAdapter(
          key: const ValueKey<String>('catch_screen.title_card'),
          child: RepaintBoundary(child: titleCard),
        ),
        if (fill)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: clearance),
              child: RepaintBoundary(child: child),
            ),
          )
        else
          SliverPadding(
            key: const ValueKey<String>('catch_screen.body'),
            padding: EdgeInsets.only(bottom: clearance),
            sliver: CatchSliverPageBody(
              clearance: clearance,
              child: RepaintBoundary(child: child),
            ),
          ),
      ],
    );
    return onRefresh == null
        ? scrolled
        : RefreshIndicator.adaptive(
            onRefresh: onRefresh,
            edgeOffset: top,
            child: scrolled,
          );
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
    this.coveredTop = 0,
    this.heroTop,
    required this.child,
  });

  final double? covered;

  /// How much the bar over the start of the body covers.
  final double coveredTop;

  /// How tall the bar over a hero is; null without one. The hero runs up under
  /// it, and its words start below the safe area, which grows with whatever
  /// the bar holds beside its row of controls.
  final double? heroTop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<CatchTabViewportScope>();
    final heroTop = this.heroTop;
    final device = MediaQuery.of(context);
    final media = heroTop == null
        ? device
        : device.copyWith(
            padding: device.padding.copyWith(
              top: math.max(
                device.padding.top,
                heroTop - CatchTopBarTokens.rowExtent,
              ),
            ),
          );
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
          topObstruction: coveredTop,
          bottomObstruction: bottomOverlayInset,
          child: child,
        ),
      ),
    );
  }
}
