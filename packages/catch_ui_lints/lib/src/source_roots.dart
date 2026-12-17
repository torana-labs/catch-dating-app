import 'source_roots.g.dart';

// Where each bounded context's source lives, read from the generated mirror of
// tool/architecture/context_map.json (tool/lib/catch_source_roots.mjs is the JavaScript
// twin). A context sits in lib/contexts/<id>/ until it names a package, then in
// packages/<package>/lib/. Lints that scope or place Catch source ask here, so
// promoting a context cannot quietly drop it out of a rule.

/// `packages/<package>/lib/` for each context promoted to a package.
final List<String> contextPackageRoots = [
  for (final package in generatedContextPackages.values)
    'packages/$package/lib/',
];

/// Where [relative] sits inside a context: its [layer] is the folder under the
/// context root (null for a file at the root, such as a barrel) and [rest] is
/// the path below the root. Null outside every context root.
({String context, String? layer, String rest})? placeContextPath(
  String relative,
) {
  if (relative.startsWith(generatedContextsRoot)) {
    final below = relative.substring(generatedContextsRoot.length).split('/');
    if (below.length < 2 || below.first.isEmpty) return null;
    return (
      context: below.first,
      layer: below.length > 2 ? below[1] : null,
      rest: below.skip(1).join('/'),
    );
  }
  for (final MapEntry(key: id, value: package)
      in generatedContextPackages.entries) {
    final prefix = 'packages/$package/lib/';
    if (!relative.startsWith(prefix)) continue;
    final below = relative.substring(prefix.length).split('/');
    return (
      context: id,
      layer: below.length > 1 ? below.first : null,
      rest: below.join('/'),
    );
  }
  return null;
}

/// Whether [relative] is in a promoted context package's lib/.
bool isContextPackageSource(String relative) =>
    contextPackageRoots.any(relative.startsWith);

/// The repository path a `package:` URI into a promoted context names.
String? contextPackageUriPath(String uri) {
  for (final package in generatedContextPackages.values) {
    final prefix = 'package:$package/';
    if (uri.startsWith(prefix)) {
      return 'packages/$package/lib/${uri.substring(prefix.length)}';
    }
  }
  return null;
}

/// The repository path [uri] names when it points into a context, through
/// the root package (package:catch_dating_app/contexts/...) or a context
/// package; null otherwise.
String? contextUriPath(String uri) {
  const rootPrefix = 'package:catch_dating_app/';
  if (uri.startsWith(rootPrefix)) {
    final path = 'lib/${uri.substring(rootPrefix.length)}';
    return placeContextPath(path) == null ? null : path;
  }
  return contextPackageUriPath(uri);
}

/// The repository folder, ending in a slash, that holds context [id]'s source.
String contextRootOf(String id) {
  final package = generatedContextPackages[id];
  return package == null
      ? '$generatedContextsRoot$id/'
      : 'packages/$package/lib/';
}

/// Whether [name] is the package a promoted context lives in.
bool isContextPackageName(String name) =>
    generatedContextPackages.containsValue(name);
