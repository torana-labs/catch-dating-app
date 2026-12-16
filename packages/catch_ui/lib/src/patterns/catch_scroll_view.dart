import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Scrolls overflow while short content fills the local viewport height.
///
/// Optional alignment, insets and a content-width cap preserve a caller-owned
/// composition. Page gutters and field paint policy belong to CatchPageBody.
class CatchScrollView extends StatelessWidget {
  const CatchScrollView({
    super.key,
    required this.child,
    this.scrollViewKey,
    this.padding = EdgeInsets.zero,
    this.maxContentWidth,
    this.alignment = Alignment.topCenter,
    this.controller,
    this.physics,
    this.primary,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
    this.clipBehavior = Clip.hardEdge,
  }) : _fills = false;

  /// Lays [child] out at least as tall as the viewport, so a column inside
  /// can share the height with Expanded and Spacer (a form pinned to the
  /// bottom, a title centred above it), and scrolls once [child] is taller.
  ///
  /// [child] is measured for its intrinsic height, so it must not hold a
  /// LayoutBuilder or a lazy list.
  const CatchScrollView.fill({
    super.key,
    required this.child,
    this.scrollViewKey,
    this.controller,
    this.primary,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  }) : padding = EdgeInsets.zero,
       maxContentWidth = null,
       alignment = Alignment.topCenter,
       physics = null,
       clipBehavior = Clip.hardEdge,
       _fills = true;

  final Widget child;
  final Key? scrollViewKey;
  final EdgeInsetsGeometry padding;
  final double? maxContentWidth;
  final AlignmentGeometry alignment;
  final ScrollController? controller;
  final ScrollPhysics? physics;
  final bool? primary;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;
  final Clip clipBehavior;
  final bool _fills;

  @override
  Widget build(BuildContext context) => _fills
      ? CustomScrollView(
          key: scrollViewKey,
          controller: controller,
          primary: primary,
          keyboardDismissBehavior: keyboardDismissBehavior,
          slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
        )
      : LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            key: scrollViewKey,
            controller: controller,
            physics: physics,
            primary: primary,
            keyboardDismissBehavior: keyboardDismissBehavior,
            clipBehavior: clipBehavior,
            child: Align(
              alignment: alignment,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.hasBoundedHeight
                      ? constraints.maxHeight
                      : 0,
                  minWidth: math.min(
                    constraints.maxWidth,
                    maxContentWidth ?? constraints.maxWidth,
                  ),
                  maxWidth: maxContentWidth ?? constraints.maxWidth,
                ),
                child: Padding(padding: padding, child: child),
              ),
            ),
          ),
        );
}
