// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:flutter/widgets.dart';

/// Whether what is built here already sits in a filled box, so a section
/// inside one draws none of its own: never a box in a box.
///
/// `CatchSurface` sets it for the blocks that hold content, and a sheet or
/// another floating block clears it, because it is a page of its own. Only
/// Host boxes its pages, so the guest app always reads false.
class CatchBoxScope extends InheritedWidget {
  const CatchBoxScope({super.key, required this.inBox, required super.child});

  final bool inBox;

  static bool of(BuildContext context) =>
      CatchRootScope.registerOf(context) == CatchRegister.quiet &&
      (context.dependOnInheritedWidgetOfExactType<CatchBoxScope>()?.inBox ??
          false);

  @override
  bool updateShouldNotify(CatchBoxScope oldWidget) => inBox != oldWidget.inBox;
}
