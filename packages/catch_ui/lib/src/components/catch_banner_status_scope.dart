import 'package:catch_ui/src/components/catch_banner_status.dart';
import 'package:flutter/widgets.dart';

/// Publishes context without drawing it. Canonical screen owners consume this
/// scope once, below their title and optional primary rail, and clear it for
/// nested content. The app publishes connectivity above the route navigator;
/// route-specific rehearsal context is supplied to its scaffold's typed slot.
///
/// The outermost scope also hears from every piece that shows a failed read
/// ([CatchShownFailure]), and holds back a status that would say it again
/// ([CatchBannerStatus.repeatsShownFailure]) while such a piece is on screen.
class CatchBannerStatusScope extends StatefulWidget {
  const CatchBannerStatusScope({
    super.key,
    required this.statuses,
    required this.child,
  });

  final List<CatchBannerStatus> statuses;
  final Widget child;

  static List<CatchBannerStatus> of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_PublishedStatuses>()
          ?.statuses ??
      const [];

  @override
  State<CatchBannerStatusScope> createState() => _CatchBannerStatusScopeState();
}

class _CatchBannerStatusScopeState extends State<CatchBannerStatusScope> {
  final _shown = _ShownFailureCount();

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final statuses = widget.statuses;
    if (_ShownFailures.maybeOf(context) != null) {
      return _PublishedStatuses(statuses: statuses, child: widget.child);
    }
    return _ShownFailures(
      count: _shown,
      child: ValueListenableBuilder<int>(
        valueListenable: _shown,
        builder: (context, shown, child) => _PublishedStatuses(
          statuses: shown == 0
              ? statuses
              : [
                  for (final status in statuses)
                    if (!status.repeatsShownFailure) status,
                ],
          child: child!,
        ),
        child: widget.child,
      ),
    );
  }
}

class _PublishedStatuses extends InheritedWidget {
  const _PublishedStatuses({required this.statuses, required super.child});

  final List<CatchBannerStatus> statuses;

  @override
  bool updateShouldNotify(_PublishedStatuses oldWidget) =>
      statuses != oldWidget.statuses;
}

/// How many pieces on screen show a failed read.
class _ShownFailureCount extends ValueNotifier<int> {
  _ShownFailureCount() : super(0);

  bool _gone = false;

  void add(int change) {
    // The frame can go away together with the piece.
    if (!_gone) value += change;
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

class _ShownFailures extends InheritedWidget {
  const _ShownFailures({required this.count, required super.child});

  final _ShownFailureCount count;

  static _ShownFailureCount? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ShownFailures>()?.count;

  @override
  bool updateShouldNotify(_ShownFailures oldWidget) => false;
}

/// Tells the app's frame that [child] shows a failed read, for as long as it
/// is on screen. The kit's own pieces wrap themselves in it, so a screen has
/// nothing to remember.
class CatchShownFailure extends StatefulWidget {
  const CatchShownFailure({super.key, required this.child});

  final Widget child;

  @override
  State<CatchShownFailure> createState() => _CatchShownFailureState();
}

class _CatchShownFailureState extends State<CatchShownFailure> {
  /// The count this piece is part of; null while it is not on screen.
  _ShownFailureCount? _counted;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another tab, or a page under this one, keeps its widgets but not its
    // tickers.
    _count(
      TickerMode.valuesOf(context).enabled
          ? _ShownFailures.maybeOf(context)
          : null,
    );
  }

  @override
  void dispose() {
    _count(null);
    super.dispose();
  }

  void _count(_ShownFailureCount? next) {
    final last = _counted;
    if (identical(next, last)) return;
    _counted = next;
    // The frame is above this piece and already built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      last?.add(-1);
      next?.add(1);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
