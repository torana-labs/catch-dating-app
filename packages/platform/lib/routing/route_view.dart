import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Where one screen keeps its peer views in its link: the query key, the
/// views it can name, and what a switch keeps.
///
/// Every `CatchViewScreen` reads and writes its view through one of these,
/// with [routeViewOf] and [switchRouteView], so a view switch works the same
/// way on every screen. `tool/architecture/check_route_view_switch.mjs`
/// enforces it. A screen whose views share a link with another
/// screen's views (the Events list beside an open event, People beside a
/// form's answers, the live console inside an event) declares its own [key],
/// so the two never overwrite each other.
@immutable
class RouteView<V extends Enum> {
  const RouteView({
    required this.key,
    required this.values,
    this.home,
    this.keeps,
  });

  /// The query key that names the view.
  final String key;

  /// Every view the key can name.
  final List<V> values;

  /// The view a link without [key] opens on. A switch to it drops [key], so
  /// the plain link stays the canonical one. Null when the screen's route
  /// picks its own opening view, so every switch writes [key].
  final V? home;

  /// The query keys a switch keeps beside [key], or null to keep the whole
  /// link. A list screen that closes the record open beside it on a switch
  /// keeps only its scope (`{'organizerId'}`).
  final Set<String>? keeps;

  /// The view [name] names, or null for none or an unknown one.
  V? parse(String? name) => name == null
      ? null
      : values.where((view) => view.name == name).firstOrNull;

  /// The view [uri] names, or null for none or an unknown one.
  V? fromUri(Uri uri) => parse(uri.queryParameters[key]);

  /// [uri] showing [view]: the same path with [key] rewritten, [also] added,
  /// and only the query keys [keeps] allows.
  Uri switched(Uri uri, V view, {Map<String, String> also = const {}}) {
    final keeps = this.keeps;
    final query = <String, String>{
      for (final entry in uri.queryParameters.entries)
        if (keeps == null || keeps.contains(entry.key)) entry.key: entry.value,
    }..remove(key);
    if (view != home) query[key] = view.name;
    query.addAll(also);
    return Uri(path: uri.path, queryParameters: query.isEmpty ? null : query);
  }
}

/// The view the link the screen is on names, or null when it names none or
/// the screen has no router (a widget test or Widgetbook), where the screen
/// keeps its view itself.
V? routeViewOf<V extends Enum>(BuildContext context, RouteView<V> routeView) {
  if (GoRouter.maybeOf(context) == null) return null;
  return routeView.fromUri(GoRouterState.of(context).uri);
}

/// Switches the screen on top to [view] in place: it rewrites the link the
/// screen is on rather than opening a page, so the header, the switcher and
/// each view's scroll stay. A page the route table builds goes to the new
/// link; a page pushed over another is replaced, keeping its key and the
/// stack beneath it.
///
/// Returns false, changing nothing, when there is no router; the caller then
/// keeps the view in its own state.
bool switchRouteView<V extends Enum>(
  BuildContext context,
  RouteView<V> routeView,
  V view, {
  Map<String, String> also = const {},
}) {
  final router = GoRouter.maybeOf(context);
  if (router == null) return false;
  final current = router.routerDelegate.currentConfiguration;
  final top = current.lastOrNull;
  // A pushed page keeps its own link; the configuration's uri is still the
  // one beneath it.
  final pushed = top is ImperativeRouteMatch ? top : null;
  final location = routeView
      .switched(pushed?.matches.uri ?? current.uri, view, also: also)
      .toString();
  if (pushed != null) {
    router.replace<void>(location);
  } else {
    router.go(location);
  }
  return true;
}
