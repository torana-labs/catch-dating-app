import 'dart:ui' show lerpDouble;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How far a page's title has moved into its bar: the one value every part of
/// the top of a screen follows as the page scrolls.
///
/// `CatchScreen` owns one and feeds it the page's scroll. The bar listens to
/// it and repaints; nothing lays out again while a finger moves.
class CatchScreenCollapse extends ChangeNotifier {
  double _title = 0;
  double _ground = 0;
  double _titleFrom = 0;
  double _groundFrom = 0;
  double _titleTo = 0;
  double _groundTo = 0;
  double _glide = 1;
  RenderBox? _heading;
  bool _disposed = false;

  /// Tells render objects at once that the page gained or lost its heading,
  /// which happens as the page builds or lays out. What builds hears it through
  /// this notifier itself, once that frame is done.
  Listenable get headingChanged => _headingChanged;
  final _HeadingNotifier _headingChanged = _HeadingNotifier();

  void _setHeading(RenderBox? value) {
    if (value == _heading) return;
    final changed = (value == null) != (_heading == null);
    _heading = value;
    if (!changed) return;
    _headingChanged.changed();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _headingChanged.dispose();
    super.dispose();
  }

  /// 0 while the page's title stands whole at the top of the page, 1 once
  /// only the bar's own small title is left.
  double get title => _title;

  /// 0 while nothing has scrolled under the bar, 1 once its ground shows.
  double get ground => _ground;

  /// Whether the page has a heading of its own ([CatchScreenTitleMarker]), which
  /// the bar's title waits for.
  bool get headed => _heading != null;

  /// How much of the bar's title shows: all of it, unless the page has a
  /// heading of its own to go under the bar first.
  double get reveal => headed ? _after(CatchTopBarTokens.titleRevealStart) : 1;

  /// How much of the capsule around a floating title shows: none while the
  /// title is large or away.
  double get capsule =>
      headed ? reveal : _after(CatchTopBarTokens.capsuleStart);

  /// How far a bar over a hero has turned from floating on it to standing over
  /// the page: from the heading reaching the bar until its title shows.
  double get offHero =>
      (_title / CatchTopBarTokens.titleRevealStart).clamp(0, 1);

  double _after(double start) => ((_title - start) / (1 - start)).clamp(0, 1);

  /// Follows the page's scroll. With [steps] (reduced motion) the title
  /// changes at once instead of along the way. [hidden] is how much of the
  /// scroll's own start a bar over it covers, for a bar the page keeps no
  /// pinned room for.
  void follow(ScrollMetrics metrics, {required bool steps, double hidden = 0}) {
    final heading = _heading;
    // A message list runs from its newest message up, so what has gone under
    // the bar is what is left above.
    final above = metrics.axisDirection == AxisDirection.up
        ? metrics.extentAfter
        : metrics.pixels;
    final double title;
    if (heading != null && heading.attached && heading.hasSize) {
      // The scroll offset at which the heading's top meets the bar's bottom:
      // the pinned room for the bar counts in it.
      final start =
          RenderAbstractViewport.of(
            heading,
          ).getOffsetToReveal(heading, 0).offset -
          hidden;
      title = heading.size.height == 0
          ? 0
          : (metrics.pixels - start) / heading.size.height;
    } else {
      title = above / CatchTopBarTokens.titleCollapseExtent;
    }
    _titleTo = steps ? (title < 1 ? 0 : 1) : title.clamp(0, 1);
    _groundTo = (above / CatchTopBarTokens.groundFadeExtent).clamp(0, 1);
    _apply();
  }

  /// Starts a move from where the title stands to another page's place, as a
  /// screen switches between views that are scrolled differently.
  void glideFromHere() {
    _titleFrom = _title;
    _groundFrom = _ground;
    _glide = 0;
  }

  /// How much of the move [glideFromHere] started is done.
  set glide(double value) {
    _glide = value;
    _apply();
  }

  void _apply() {
    final title = lerpDouble(_titleFrom, _titleTo, _glide)!;
    final ground = lerpDouble(_groundFrom, _groundTo, _glide)!;
    if (title == _title && ground == _ground) return;
    _title = title;
    _ground = ground;
    notifyListeners();
  }
}

class _HeadingNotifier extends ChangeNotifier {
  void changed() => notifyListeners();
}

/// What the top of a screen shares between its bar, its title card and any
/// [CatchScreenTitleMarker] in its body.
@immutable
class CatchScreenTitle {
  const CatchScreenTitle({
    required this.collapse,
    required this.overBody,
    required this.carded,
    this.settled = false,
    this.title,
    this.kicker,
  });

  final CatchScreenCollapse collapse;

  /// Whether the page scrolls under its bar, so its title starts large and
  /// shrinks into it: a phone's tab and pushed pages.
  final bool overBody;

  /// Whether the page starts with a title card, which then shows [title] and
  /// [kicker] in the bar's place.
  final bool carded;

  /// Whether the bar's title is always small: over a body that scrolls itself.
  final bool settled;
  final String? title;
  final String? kicker;

  @override
  bool operator ==(Object other) =>
      other is CatchScreenTitle &&
      other.collapse == collapse &&
      other.overBody == overBody &&
      other.carded == carded &&
      other.settled == settled &&
      other.title == title &&
      other.kicker == kicker;

  @override
  int get hashCode =>
      Object.hash(collapse, overBody, carded, settled, title, kicker);
}

/// Publishes a screen's [CatchScreenTitle]. `CatchScreen` provides it.
class CatchScreenTitleScope extends InheritedWidget {
  const CatchScreenTitleScope({
    super.key,
    required this.data,
    required super.child,
  });

  final CatchScreenTitle data;

  /// Null outside a screen.
  static CatchScreenTitle? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchScreenTitleScope>()?.data;

  @override
  bool updateShouldNotify(CatchScreenTitleScope oldWidget) =>
      data != oldWidget.data;
}

/// Marks [child] as the page's own heading: the bar shows its title only once
/// this has scrolled under it, so the two never say it at the same time.
///
/// A title card marks its title itself. A page with a drawn heading, such as an
/// organizer's name under their photo, wraps that heading in one of these. A
/// page has one heading. Outside a screen it does nothing.
class CatchScreenTitleMarker extends SingleChildRenderObjectWidget {
  const CatchScreenTitleMarker({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderScreenHeading(CatchScreenTitleScope.maybeOf(context)?.collapse);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderScreenHeading).collapse =
        CatchScreenTitleScope.maybeOf(context)?.collapse;
  }
}

class _RenderScreenHeading extends RenderProxyBox {
  _RenderScreenHeading(this._collapse);

  CatchScreenCollapse? _collapse;

  set collapse(CatchScreenCollapse? value) {
    if (value == _collapse) return;
    if (attached) _leave();
    _collapse = value;
    if (attached) _collapse?._setHeading(this);
  }

  void _leave() {
    if (_collapse?._heading == this) _collapse?._setHeading(null);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _collapse?._setHeading(this);
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }
}
