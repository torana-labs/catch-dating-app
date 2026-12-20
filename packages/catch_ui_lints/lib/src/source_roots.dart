import 'source_roots.g.dart';

// Where each bounded context's source lives, read from the generated mirror of
// tool/architecture/context_map.json (tool/lib/catch_source_roots.mjs is the JavaScript
// twin). Every context is its own package, in packages/<package>/lib/. Lints
// that scope or place Catch source ask here, so a new context package cannot
// quietly drop out of a rule.

/// `packages/<package>/lib/` for each context.
final List<String> contextPackageRoots = [
  for (final package in generatedContextPackages.values)
    'packages/$package/lib/',
];

/// Where [relative] sits inside a context: its [layer] is the folder under the
/// context root (null for a file at the root, such as a barrel) and [rest] is
/// the path below the root. Null outside every context package's lib/.
({String context, String? layer, String rest})? placeContextPath(
  String relative,
) {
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

/// Where contexts lived before each became a package (#1481). It stays
/// empty: a file under it is unmapped, and tool/architecture/check_context_map.mjs
/// fails it too. The JavaScript twin is retiredContextsRoot in
/// tool/lib/catch_source_roots.mjs.
const retiredContextsRoot = 'lib/contexts/';

/// Whether [relative] is in a context package's lib/.
bool isContextPackageSource(String relative) =>
    contextPackageRoots.any(relative.startsWith);

/// The repository path a `package:` URI into a context package names.
String? contextPackageUriPath(String uri) {
  for (final package in generatedContextPackages.values) {
    final prefix = 'package:$package/';
    if (uri.startsWith(prefix)) {
      return 'packages/$package/lib/${uri.substring(prefix.length)}';
    }
  }
  return null;
}

/// The repository path [uri] names when it points into a context package;
/// null otherwise.
String? contextUriPath(String uri) => contextPackageUriPath(uri);

/// The repository folder, ending in a slash, that holds context [id]'s source.
String contextRootOf(String id) {
  final package = generatedContextPackages[id];
  if (package == null) throw ArgumentError.value(id, 'id', 'not a context');
  return 'packages/$package/lib/';
}

/// Whether [name] is the package a context lives in.
bool isContextPackageName(String name) =>
    generatedContextPackages.containsValue(name);
