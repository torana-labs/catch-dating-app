import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/components/catch_menu_row.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:catch_ui/src/primitives/catch_divider.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_row_lines_layout.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

typedef CatchMenuBuilder =
    Widget Function(
      BuildContext context,
      MenuController controller,
      Widget? child,
    );

/// Canonical menu panel, optionally anchored to a caller-owned trigger.
class CatchMenu<T> extends StatefulWidget {
  const CatchMenu({super.key, required this.items, this.onSelected, this.width})
    : builder = null,
      controller = null,
      alignmentOffset = const Offset(0, CatchLayout.menuAnchorGap);

  /// A menu that opens from [builder]'s control and closes on a pick.
  ///
  /// It opens under the control when it fits there, above it when it fits
  /// only there, and otherwise on the side with more room, where it scrolls.
  /// It never covers the control or runs past the page's edges.
  ///
  /// It is as wide as its control, a field or a button. Around a control that
  /// takes no width of its own, such as a glyph in a row, it is
  /// [CatchLayout.actionMenuWidth].
  const CatchMenu.anchored({
    super.key,
    required this.items,
    required CatchMenuBuilder this.builder,
    this.controller,
    this.onSelected,
    this.width,
    this.alignmentOffset = const Offset(0, CatchLayout.menuAnchorGap),
  });

  final CatchMenuBuilder? builder;
  final MenuController? controller;

  /// How far the menu starts from the control's start edge, and the gap
  /// between the two on whichever side it opens.
  final Offset alignmentOffset;
  final List<CatchMenuItem<T>> items;
  final void Function(T value, CatchMenuItem<T> item)? onSelected;
  final double? width;

  @override
  State<CatchMenu<T>> createState() => _CatchMenuState<T>();
}

class _CatchMenuState<T> extends State<CatchMenu<T>> {
  final _anchorKey = GlobalKey();
  final _menuScopeNode = FocusScopeNode(debugLabel: 'CatchMenu');
  MenuController? _ownController;

  MenuController get _controller =>
      widget.controller ?? (_ownController ??= MenuController());

  @override
  void dispose() {
    _menuScopeNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.builder case final builder?) {
      final viewport = CatchMenuViewport.from(context);
      return LayoutBuilder(
        builder: (context, constraints) => RawMenuAnchor(
          controller: _controller,
          // Placed by [CatchMenuLayout] against the control.
          overlayBuilder: (context, info) {
            // The overlay may start away from the window's corner, as beside a rail.
            final anchorBox =
                _anchorKey.currentContext?.findRenderObject() as RenderBox?;
            final overlayOrigin = anchorBox == null || !anchorBox.hasSize
                ? Offset.zero
                : anchorBox.localToGlobal(Offset.zero) -
                      info.anchorRect.topLeft;
            return ConstrainedBox(
              constraints: BoxConstraints.loose(info.overlaySize),
              child: CustomSingleChildLayout(
                delegate: CatchMenuLayout(
                  anchorRect: info.anchorRect,
                  usableRect: viewport.usableRect.shift(-overlayOrigin),
                  offset: widget.alignmentOffset,
                  textDirection: Directionality.of(context),
                ),
                child: TapRegion(
                  groupId: info.tapRegionGroupId,
                  onTapOutside: (_) => _controller.close(),
                  child: Actions(
                    actions: <Type, Action<Intent>>{
                      DismissIntent: DismissMenuAction(controller: _controller),
                    },
                    child: Shortcuts(
                      shortcuts: _menuShortcuts,
                      child: FocusScope(
                        node: _menuScopeNode,
                        skipTraversal: true,
                        child: Material(
                          type: MaterialType.transparency,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? CatchMotion.none
                                : CatchMotion.fast,
                            curve: CatchMotion.standardCurve,
                            builder: (context, shown, child) => Opacity(
                              opacity: shown,
                              child: Transform.scale(
                                scale: 0.96 + 0.04 * shown,
                                child: child,
                              ),
                            ),
                            child: CatchMenu<T>(
                              width:
                                  widget.width ??
                                  (constraints.hasBoundedWidth
                                      ? constraints.maxWidth
                                      : CatchLayout.actionMenuWidth),
                              items: widget.items,
                              onSelected: (value, item) {
                                // First, so it is not left over what opens next.
                                _controller.close();
                                widget.onSelected?.call(value, item);
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
          builder: (context, controller, child) => KeyedSubtree(
            key: _anchorKey,
            child: builder(context, controller, child),
          ),
        ),
      );
    }
    final mediaQuery = MediaQuery.of(context);
    final viewportHeight = math.max(
      0.0,
      mediaQuery.size.height - mediaQuery.padding.vertical,
    );
    final maxHeight = CatchLayout.menuMaxHeightFor(viewportHeight);

    return CatchPaintSurface(
      emphasis: CatchSurfaceEmphasis.floating,
      // At night a shadow says little, so what floats is lighter than the page.
      backgroundColor: CatchTokens.of(context).raised,
      radius: CatchRadius.xl,
      padding: EdgeInsets.zero,
      width: widget.width,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          primary: false,
          child: CatchRowLinesLayout(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final indexed in widget.items.indexed) ...[
                  if (indexed.$1 > 0 && indexed.$2.startsSection)
                    const CatchRowDividerLayout.asDrawn(
                      child: CatchDivider.fieldRow(indent: 0),
                    ),
                  CatchMenuRow<T>(
                    item: indexed.$2,
                    onSelected: widget.onSelected,
                    besideDots: widget.items.any((item) => item.format != null),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The part of the window an anchored Catch menu may use.
@immutable
class CatchMenuViewport {
  const CatchMenuViewport({required this.usableRect});

  /// The window less the device insets, the keyboard and the shell's floating
  /// bar, inset by [CatchLayout.menuViewportInset].
  ///
  /// The menu's overlay belongs to the navigator and cannot see the shell's
  /// own padding, so this is read where the control is.
  factory CatchMenuViewport.from(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    // A scaffold takes the keyboard out of what its body sees.
    final view = MediaQueryData.fromView(View.of(context));
    final bottomCover = [
      mediaQuery.padding.bottom,
      mediaQuery.viewInsets.bottom,
      view.viewInsets.bottom,
      CatchTabViewportScope.bottomOverlayInsetOf(context),
    ].reduce(math.max);
    final inset = CatchLayout.menuViewportInset;
    final left = mediaQuery.padding.left + inset;
    final top = mediaQuery.padding.top + inset;
    return CatchMenuViewport(
      usableRect: Rect.fromLTRB(
        left,
        top,
        math.max(
          left,
          mediaQuery.size.width - mediaQuery.padding.right - inset,
        ),
        math.max(top, mediaQuery.size.height - bottomCover - inset),
      ),
    );
  }

  final Rect usableRect;
}

/// Places an open menu beside its control, never over it.
class CatchMenuLayout extends SingleChildLayoutDelegate {
  const CatchMenuLayout({
    required this.anchorRect,
    required this.usableRect,
    required this.offset,
    required this.textDirection,
  });

  /// The control, in the overlay's coordinates.
  final Rect anchorRect;

  /// Where a menu may paint, in the overlay's coordinates.
  final Rect usableRect;

  /// From the control's start edge, and the gap between the two.
  final Offset offset;
  final TextDirection textDirection;

  double get _below =>
      math.max(0, usableRect.bottom - anchorRect.bottom - offset.dy);
  double get _above => math.max(0, anchorRect.top - offset.dy - usableRect.top);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        // The page, or the control where that is wider still.
        maxWidth: math.min(
          constraints.maxWidth,
          math.max(usableRect.width, anchorRect.width),
        ),
        maxHeight: math.min(constraints.maxHeight, math.max(_below, _above)),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    // No taller than the roomier side, so it always fits one of the two.
    final y = childSize.height <= _below
        ? anchorRect.bottom + offset.dy
        : anchorRect.top - offset.dy - childSize.height;
    final x = switch (textDirection) {
      TextDirection.ltr => anchorRect.left + offset.dx,
      TextDirection.rtl => anchorRect.right - offset.dx - childSize.width,
    };
    // A control wider than the menu's own inset keeps the menu on its edges.
    final left = math.max(0.0, math.min(usableRect.left, anchorRect.left));
    final right = math.min(
      size.width,
      math.max(usableRect.right, anchorRect.right),
    );
    return Offset(x.clamp(left, math.max(left, right - childSize.width)), y);
  }

  @override
  bool shouldRelayout(CatchMenuLayout oldDelegate) =>
      anchorRect != oldDelegate.anchorRect ||
      usableRect != oldDelegate.usableRect ||
      offset != oldDelegate.offset ||
      textDirection != oldDelegate.textDirection;
}

const _menuShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.gameButtonA): ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
  SingleActivator(LogicalKeyboardKey.arrowDown): DirectionalFocusIntent(
    TraversalDirection.down,
  ),
  SingleActivator(LogicalKeyboardKey.arrowUp): DirectionalFocusIntent(
    TraversalDirection.up,
  ),
};
