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
  ) => _standingIn(ModalRoute.of(context), context);

  /// Goes back from the page [context] is in: what every back arrow and close
  /// does.
  static void goBack(BuildContext context) {
    if (maybeOf(context) case final scope?) return scope.onBack();
    final last = _standingIn(null, context);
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
    final last = navigator.canPop() ? null : _standingIn(null, context);
    last == null ? navigator.pop() : last.onDone();
  }

  /// What the nearest scope answers when it stands in [route]. The one above
  /// the app's Navigator stands in none.
  static ({VoidCallback onBack, VoidCallback onDone})? _standingIn(
    ModalRoute<Object?>? route,
    BuildContext context,
  ) {
    final element = context
        .getElementForInheritedWidgetOfExactType<CatchWorkspaceBackScope>();
    if (element == null || ModalRoute.of(element) != route) return null;
    final scope = element.widget as CatchWorkspaceBackScope;
    return (onBack: scope.onBack, onDone: scope.onDone ?? scope.onBack);
  }

  @override
  bool updateShouldNotify(CatchWorkspaceBackScope oldWidget) =>
      onBack != oldWidget.onBack || onDone != oldWidget.onDone;
}
