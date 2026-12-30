import 'dart:ui' show lerpDouble;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_title_card.dart';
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

  /// 0 while the page's title stands whole at the top of the page, 1 once
  /// only the bar's own small title is left.
  double get title => _title;

  /// 0 while nothing has scrolled under the bar, 1 once its ground shows.
  double get ground => _ground;

  /// Whether the page has a heading of its own ([CatchScreenHeading]), which
  /// the bar's title waits for.
  bool get headed => _heading != null;

  /// Follows the page's scroll. With [steps] (reduced motion) the title
  /// changes at once instead of along the way. [hidden] is how much of the
  /// scroll's own start a bar over it covers, for a bar the page keeps no
  /// pinned room for.
  void follow(ScrollMetrics metrics, {required bool steps, double hidden = 0}) {
    final heading = _heading;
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
      title = metrics.pixels / CatchTopBarTokens.titleCollapseExtent;
    }
    _titleTo = steps ? (title < 1 ? 0 : 1) : title.clamp(0, 1);
    _groundTo = (metrics.pixels / CatchTopBarTokens.groundFadeExtent).clamp(
      0,
      1,
    );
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

/// Publishes a page's [CatchScreenCollapse] to its bar, its title card and any
/// [CatchScreenHeading] in its body.
class CatchScreenCollapseScope extends InheritedWidget {
  const CatchScreenCollapseScope({
    super.key,
    required this.collapse,
    required this.overBody,
    this.title,
    this.kicker,
    this.card,
    required super.child,
  });

  final CatchScreenCollapse collapse;

  /// Whether the page scrolls under its bar, so its title starts large and
  /// shrinks into it: a phone's tab and pushed pages.
  final bool overBody;

  /// The page's title and context line, which the [card] shows where the bar
  /// does not.
  final String? title;
  final String? kicker;
  final CatchTitleCard? card;

  static CatchScreenCollapseScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchScreenCollapseScope>();

  @override
  bool updateShouldNotify(CatchScreenCollapseScope oldWidget) =>
      collapse != oldWidget.collapse ||
      overBody != oldWidget.overBody ||
      title != oldWidget.title ||
      kicker != oldWidget.kicker ||
      card != oldWidget.card;
}

/// Marks [child] as the page's own heading: the bar shows its title only once
/// this has scrolled under it, so the two never say it at the same time.
///
/// A title card marks its title itself. A page with a drawn heading, such as an
/// organizer's name under their photo, wraps that heading in one of these. A
/// page has one heading. Outside a screen it does nothing.
class CatchScreenHeading extends SingleChildRenderObjectWidget {
  const CatchScreenHeading({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderScreenHeading(CatchScreenCollapseScope.maybeOf(context)?.collapse);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderScreenHeading).collapse =
        CatchScreenCollapseScope.maybeOf(context)?.collapse;
  }
}

class _RenderScreenHeading extends RenderProxyBox {
  _RenderScreenHeading(this._collapse);

  CatchScreenCollapse? _collapse;

  set collapse(CatchScreenCollapse? value) {
    if (value == _collapse) return;
    if (attached) _leave();
    _collapse = value;
    if (attached) _collapse?._heading = this;
  }

  void _leave() {
    if (_collapse?._heading == this) _collapse?._heading = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _collapse?._heading = this;
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }
}
