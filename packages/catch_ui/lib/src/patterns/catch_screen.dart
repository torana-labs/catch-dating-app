import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_banner.dart';
import 'package:catch_ui/src/components/catch_banner_status.dart';
import 'package:catch_ui/src/components/catch_banner_status_scope.dart';
import 'package:catch_ui/src/components/catch_dock.dart';
import 'package:catch_ui/src/components/catch_top_bar.dart';
import 'package:catch_ui/src/patterns/catch_app_shell.dart';
import 'package:catch_ui/src/patterns/catch_row_viewport.dart';
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:material_ui/material_ui.dart';

/// What a screen tells the parts inside it.
@immutable
class CatchScreenScopeData {
  const CatchScreenScopeData({
    required this.scrolled,
    this.contentBelow = false,
    this.ground,
  });

  static const double _scrolledAfter = 4;

  /// Whether the body has scrolled past 4 px: the top bar shows its hairline
  /// and a `subject` bar turns solid.
  final bool scrolled;

  /// Whether the body's content runs on below the viewport, under the dock:
  /// the dock shows its hairline only then.
  final bool contentBelow;

  /// The ground of the page whose body scrolled: the dock paints it, so the
  /// dock and the page are one surface. Null until the body first lays out.
  final Color? ground;

  /// This data after [notification] from the body, or null when it is not
  /// the body's own vertical scroll. A tab the shell keeps offstage still
  /// lays out; while [listener] is on stage, only the visible tab counts.
  CatchScreenScopeData? after(
    Notification notification,
    BuildContext listener,
  ) {
    final (depth, metrics, source) = switch (notification) {
      ScrollNotification(:final depth, :final metrics, :final context) => (
        depth,
        metrics,
        context,
      ),
      ScrollMetricsNotification(:final depth, :final metrics, :final context) =>
        (depth, metrics, context),
      _ => (-1, null, null),
    };
    if (depth != 0 || metrics == null || metrics.axis != Axis.vertical) {
      return null;
    }
    final live = source != null && source.mounted;
    if (live &&
        TickerMode.getValuesNotifier(source).value.enabled !=
            TickerMode.getValuesNotifier(listener).value.enabled) {
      return null;
    }
    return CatchScreenScopeData(
      scrolled: metrics.pixels > _scrolledAfter,
      contentBelow: metrics.extentAfter > precisionErrorTolerance,
      ground:
          (live ? Scaffold.maybeOf(source)?.widget.backgroundColor : null) ??
          ground,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CatchScreenScopeData &&
      other.scrolled == scrolled &&
      other.contentBelow == contentBelow &&
      other.ground == ground;

  @override
  int get hashCode => Object.hash(scrolled, contentBelow, ground);
}

/// Publishes a screen's scroll state to its top bar, body and dock.
/// [CatchScreen] provides it for its frame. A dock in a scaffold follows the
/// scaffold's scroll itself.
class CatchScreenScope extends InheritedWidget {
  const CatchScreenScope({super.key, required this.data, required super.child});

  final CatchScreenScopeData data;

  static CatchScreenScopeData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchScreenScope>()?.data;

  /// False outside a screen.
  static bool scrolledOf(BuildContext context) =>
      maybeOf(context)?.scrolled ?? false;

  /// False outside a screen.
  static bool contentBelowOf(BuildContext context) =>
      maybeOf(context)?.contentBelow ?? false;

  @override
  bool updateShouldNotify(CatchScreenScope oldWidget) => data != oldWidget.data;
}

/// One screen's frame, inside a [CatchAppShell] or alone: the top bar, the
/// body, the dock and an overlay.
///
/// It owns the scroll state the top bar and the dock read
/// ([CatchScreenScope]: scrolled once the body's vertical scroll passes 4 px,
/// content below while the body runs on under the dock). It places the top bar
/// above the body, or over it for a `subject` bar so the hero runs under the
/// status bar; it keeps the dock below the body, so the body never runs under
/// it, and the dock chooses its own `bar` or `card` placement from the size
/// class; and it keeps the body and the dock clear of a floating bottom bar
/// the shell reports through [CatchShellScope].
///
/// With [bodyScrolls] (the default) the screen scrolls [body] and ends it
/// clear of the device's bottom inset; otherwise [body] fills the frame and
/// owns its scrolling, and the screen still listens to it.
///
/// App-wide statuses (offline) show as a banner under the top bar, or under
/// the status bar on a screen without one, and the screen clears them for
/// what it contains so no nested frame repeats them.
///
/// The frame is hosted in the one canonical Material scaffold, so snackbars,
/// keyboard insets and Material ink behave as on every other screen.
class CatchScreen extends StatefulWidget {
  const CatchScreen({
    super.key,
    this.topBar,
    required this.body,
    this.dock,
    this.overlay,
    this.bodyScrolls = true,
  }) : _fullBleed = false;

  /// A screen drawn edge to edge with no top bar, no dock and no status
  /// banner: a map, a splash, a welcome. [body] runs under the status bar and
  /// the home indicator and places its own controls clear of them.
  const CatchScreen.fullBleed({super.key, required this.body, this.overlay})
    : topBar = null,
      dock = null,
      bodyScrolls = false,
      _fullBleed = true;

  final CatchTopBar? topBar;
  final Widget body;
  final CatchDock? dock;

  /// Drawn over the body and the top bar: a sheet scrim, a toast, a spotlight.
  final Widget? overlay;
  final bool bodyScrolls;
  final bool _fullBleed;

  @override
  State<CatchScreen> createState() => _CatchScreenState();
}

class _CatchScreenState extends State<CatchScreen> {
  CatchScreenScopeData _data = const CatchScreenScopeData(scrolled: false);

  /// Scrolling and metrics changes alike, so a restored or programmatic
  /// offset marks the screen scrolled as a drag does.
  bool _handleScroll(Notification notification) {
    final data = _data.after(notification, context);
    if (data != null && data != _data) setState(() => _data = data);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CatchTokens.of(context);
    final topBar = widget.topBar;
    final dock = widget.dock;
    final overlay = widget.overlay;
    final shell = CatchShellScope.maybeOf(context);
    final shellInset = shell?.bottomInset ?? 0;
    final overHero = topBar?.variant == CatchTopBarVariant.subject;
    final bottomClearance = shellInset > 0
        ? shellInset
        : MediaQuery.paddingOf(context).bottom;
    final bodyClearance = dock == null ? bottomClearance : 0.0;
    // The scrolling body is held open to the visible height above any shell
    // bar, as CatchScrollView holds a page body, so a page's sole empty state
    // centres in it without the page scrolling.
    final body = widget.bodyScrolls
        ? LayoutBuilder(
            builder: (context, viewport) => SingleChildScrollView(
              primary: true,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(bottom: bodyClearance),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: viewport.hasBoundedHeight
                      ? math.max(0, viewport.maxHeight - bodyClearance)
                      : 0,
                ),
                child: widget.body,
              ),
            ),
          )
        : widget.body;
    final fullBleed = widget._fullBleed;
    // The banner keeps its own slot, so a status coming or going never
    // changes the ancestry of the body and its focused fields.
    final statuses = fullBleed
        ? const <CatchBannerStatus>[]
        : CatchBannerStatusScope.of(context);
    final Widget banner = statuses.isEmpty
        ? const SizedBox.shrink()
        : CatchBanner.statuses(statuses: statuses);
    final listened = NotificationListener<Notification>(
      onNotification: _handleScroll,
      child: CatchBannerStatusScope(statuses: const [], child: body),
    );
    final frame = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (topBar != null && !overHero) topBar,
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: fullBleed
                    ? listened
                    : SafeArea(
                        top: topBar == null,
                        bottom: false,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!overHero) banner,
                            Expanded(child: listened),
                          ],
                        ),
                      ),
              ),
              if (topBar != null && overHero)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [topBar, banner],
                  ),
                ),
            ],
          ),
        ),
        if (dock != null)
          Padding(
            padding: EdgeInsets.only(bottom: shellInset),
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: shellInset > 0,
              child: dock,
            ),
          ),
      ],
    );
    // The one Material scaffold in the app: snackbars, keyboard insets, the
    // primary scroll controller and Material ink all hang off it.
    return Scaffold(
      backgroundColor: tokens.ground,
      body: CatchRowViewport(
        child: CatchScreenScope(
          data: _data,
          // One stack whether or not an overlay shows, so a toast coming and
          // going never rebuilds the frame or loses its scroll position.
          child: Stack(
            children: [
              Positioned.fill(child: frame),
              if (overlay != null) Positioned.fill(child: overlay),
            ],
          ),
        ),
      ),
    );
  }
}
