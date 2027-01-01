import 'package:catch_ui/src/foundations/catch_copy.dart';
import 'package:flutter/widgets.dart';

/// Gives every kit piece under it the app's standard words, so no screen
/// passes them. An app puts one at its root, above the navigator, where
/// sheets and dialogs find it too.
class CatchCopyScope extends InheritedWidget {
  const CatchCopyScope({super.key, required this.copy, required super.child});

  final CatchCopy copy;

  /// The nearest scope's words, or plain English outside every scope.
  static CatchCopy of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchCopyScope>()?.copy ??
      CatchCopy.english;

  @override
  bool updateShouldNotify(CatchCopyScope oldWidget) => copy != oldWidget.copy;
}
