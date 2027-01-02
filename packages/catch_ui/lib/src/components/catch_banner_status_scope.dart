import 'package:catch_ui/src/components/catch_banner_status.dart';
import 'package:flutter/widgets.dart';

/// Publishes context without drawing it. Canonical screen owners consume this
/// scope once, below their title and optional primary rail, and clear it for
/// nested content. The app publishes connectivity above the route navigator;
/// route-specific rehearsal context is supplied to its scaffold's typed slot.
class CatchBannerStatusScope extends InheritedWidget {
  const CatchBannerStatusScope({
    super.key,
    required this.statuses,
    required super.child,
  }) : _cause = null;

  /// The body under a line that is drawn: nothing in it draws the line again,
  /// but a page that failed still knows the cause.
  CatchBannerStatusScope.drawn(
    BuildContext context, {
    super.key,
    required super.child,
  }) : statuses = const [],
       _cause = causeOf(context);

  final List<CatchBannerStatus> statuses;
  final CatchBannerStatus? _cause;

  /// What holds for the whole app and explains why a page didn't load.
  static CatchBannerStatus? causeOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<CatchBannerStatusScope>();
    return scope?._cause ??
        scope?.statuses.where((status) => status.failure != null).firstOrNull;
  }

  static List<CatchBannerStatus> of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CatchBannerStatusScope>()
          ?.statuses ??
      const [];

  @override
  bool updateShouldNotify(CatchBannerStatusScope oldWidget) =>
      statuses != oldWidget.statuses || _cause != oldWidget._cause;
}
