// Flutter 3.47 moved Material and Cupertino out of the SDK into the
// material_ui and cupertino_ui packages, and 3.50 deprecated the SDK copies.
// Rules that ask whether an element is one of Flutter's own accept either
// home, so they keep firing across the move.

/// Whether [uri] is a library of the Flutter SDK or of its design packages.
bool isFlutterLibraryUri(String? uri) =>
    uri != null &&
    (uri.startsWith('package:flutter/') ||
        uri.startsWith('package:material_ui/') ||
        uri.startsWith('package:cupertino_ui/'));

/// Whether [uri] is the Material library file [file], such as
/// `scaffold.dart`, in the SDK copy or in the material_ui package.
bool isMaterialLibraryFile(String? uri, String file) =>
    uri == 'package:flutter/src/material/$file' ||
    uri == 'package:material_ui/src/$file';
