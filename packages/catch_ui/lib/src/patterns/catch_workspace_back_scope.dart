import 'dart:async';

import 'package:flutter/widgets.dart';

/// How the page inside closes. The route owns it; bars and buttons consume it.
///
/// Whatever frames a routed page provides it, because only the router knows
/// what a page was opened from. The page's own Navigator does not: a page
/// opened from another tab is alone in one, and popping that does nothing.
///
/// It answers for its own route. A screen a page opens over itself, such as a
/// map picker, closes through the Navigator it was pushed on.
///
/// One above the app's Navigator answers last: for a page a link, a push or a
/// jump opened, with no page beneath it to go back to.
class CatchWorkspaceBackScope extends InheritedWidget {
  const CatchWorkspaceBackScope({
    super.key,
    required this.onBack,
    this.onDone,
    required super.child,
  });

  /// Back, close or cancel. A page that asks first is heard.
  final VoidCallback onBack;

  /// The page has done its task, so there is nothing left to ask. Null does
  /// what [onBack] does.
  final VoidCallback? onDone;

  /// How the page [context] is in closes, or null where nothing frames it. For
  /// callbacks: it does not rebuild with the scope.
  static ({VoidCallback onBack, VoidCallback onDone})? maybeOf(
    BuildContext context,
  ) {
    final element = context
        .getElementForInheritedWidgetOfExactType<CatchWorkspaceBackScope>();
    if (element == null || ModalRoute.of(element) != ModalRoute.of(context)) {
      return null;
    }
    final scope = element.widget as CatchWorkspaceBackScope;
    return (onBack: scope.onBack, onDone: scope.onDone ?? scope.onBack);
  }

  /// Goes back from the page [context] is in: what every back arrow and close
  /// does.
  static void goBack(BuildContext context) {
    if (maybeOf(context) case final scope?) return scope.onBack();
    final last = _aboveNavigator(context);
    unawaited(
      Navigator.of(context).maybePop().then((heard) {
        if (!heard) last?.onBack();
      }),
    );
  }

  /// Closes the page [context] is in once its task is done, without asking.
  static void finish(BuildContext context) {
    if (maybeOf(context) case final scope?) return scope.onDone();
    final navigator = Navigator.of(context);
    final last = navigator.canPop() ? null : _aboveNavigator(context);
    last == null ? navigator.pop() : (last.onDone ?? last.onBack)();
  }

  static CatchWorkspaceBackScope? _aboveNavigator(BuildContext context) {
    final element = context
        .getElementForInheritedWidgetOfExactType<CatchWorkspaceBackScope>();
    return element == null || ModalRoute.of(element) != null
        ? null
        : element.widget as CatchWorkspaceBackScope;
  }

  @override
  bool updateShouldNotify(CatchWorkspaceBackScope oldWidget) =>
      onBack != oldWidget.onBack || onDone != oldWidget.onDone;
}
