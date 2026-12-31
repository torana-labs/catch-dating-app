// catch_ui: internal
import 'package:flutter/widgets.dart';

/// Whether what is built here already sits in a filled box, so a section
/// inside one draws none of its own: never a box in a box.
///
/// `CatchSurface` sets it for the blocks that hold content, and a sheet or
/// another floating block clears it, because it is a page of its own.
class CatchBoxScope extends InheritedWidget {
  const CatchBoxScope({super.key, required this.inBox, required super.child});

  final bool inBox;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchBoxScope>()?.inBox ??
      false;

  @override
  bool updateShouldNotify(CatchBoxScope oldWidget) => inBox != oldWidget.inBox;
}
