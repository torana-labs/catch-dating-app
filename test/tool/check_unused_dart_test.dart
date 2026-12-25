// ignore_for_file: avoid_relative_lib_imports

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/audit/check_unused_dart.dart';

void main() {
  test('code no app reaches is listed, whoever else uses it', () async {
    final unused = await _unusedIn({
      'apps/demo/lib/main.dart': '''
import 'package:kit/kit.dart';
void main() => Used().shown();
''',
      'packages/kit/lib/kit.dart': '''
import 'gallery.dart';
part 'kit.g.dart';

abstract class Base { void hook(); }

class Used extends Base {
  void shown() { _helper(); hook(); _\$made(); 'a'.loud; Kind.values; }
  void neverCalled() => onlyFromUnused();
  @override
  void hook() => fromOverride();
  static const spare = 1;
}

void _helper() {}
void onlyFromUnused() {}
void fromOverride() => ++_shows + _hides++;
int _shows = 0;
int _hides = 0;
void fromGenerated() {}

extension Loud on String { String get loud => this; String get quiet => this; }
enum Kind { one, two }
class Orphan { void inside() {} }
''',
      'packages/kit/lib/kit.g.dart': '''
part of 'kit.dart';
void _\$made() => fromGenerated();
void _\$spareGenerated() {}
''',
      'packages/kit/lib/gallery.dart': 'class GalleryOnly {}',
      'packages/kit/test/kit_test.dart': '''
import 'package:kit/gallery.dart';
void main() => GalleryOnly();
''',
    });
    expect(unused, [
      'GalleryOnly',
      'Used.neverCalled',
      'Used.spare',
      'onlyFromUnused',
      'Loud.quiet',
      'Orphan',
    ]);
  });

  test('a widget only its test and its gallery page draw is unused', () async {
    const drawsIt = '''
import 'package:kit/kit.dart';
void main() => const ShownOnlyInGallery();
''';
    final unused = await _unusedIn({
      'apps/demo/lib/main.dart': '''
import 'package:kit/kit.dart';
void main() => Live.first;
''',
      'packages/kit/lib/kit.dart': '''
typedef Label = String;
class Live { static const Label first = 'a'; }
class ShownOnlyInGallery { const ShownOnlyInGallery(); }
''',
      'packages/kit/test/kit_test.dart': drawsIt,
      'widgetbook/lib/main.dart': drawsIt,
      'packages/catch_test_support/lib/samples.dart': drawsIt,
      'packages/catch_test_support/pubspec.yaml': 'name: catch_test_support',
    });
    expect(unused, ['ShownOnlyInGallery']);
  });

  test('a mixin member that keeps an interface promise is used', () async {
    final unused = await _unusedIn({
      'apps/demo/lib/main.dart': '''
void main() => print(read(Field()));
int read(Settings settings) => settings.lines;

abstract interface class Settings { int get lines; }
mixin Values { int get lines => 1; int get spare => 2; }
class Field with Values implements Settings {}
''',
    });
    expect(unused, ['Values.spare']);
  });

  test('a stated reason keeps code and what it needs', () async {
    final unused = await _unusedIn({
      'apps/demo/lib/main.dart': '''
void main() {}

/// @feature saved-venues
void waiting() => _needed();
void _needed() {}

/// @internal A test swaps the clock here.
void door() {}

/// Says nothing about why.
void plain() {}
''',
    });
    expect(unused, ['plain']);
  });

  test('a file only one platform loads is used', () async {
    final unused = await _unusedIn({
      'apps/demo/lib/main.dart': '''
import 'stub.dart' if (dart.library.js_interop) 'web.dart';
void main() => open();
''',
      'apps/demo/lib/stub.dart': 'void open() {}',
      'apps/demo/lib/web.dart': 'void open() {} void stray() {}',
    });
    expect(unused, isEmpty);
  });
}

Future<List<String>> _unusedIn(Map<String, String> files) async {
  final root = Directory(
    Directory.systemTemp
        .createTempSync('unused_dart_')
        .resolveSymbolicLinksSync(),
  );
  addTearDown(() => root.deleteSync(recursive: true));
  void write(String path, String text) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
  const packages = {'demo': 'apps/demo', 'kit': 'packages/kit'};
  for (final MapEntry(:key, :value) in packages.entries) {
    write('$value/pubspec.yaml', 'name: $key\n');
    write('$value/lib/.keep', '');
  }
  files.forEach(write);
  write(
    '.dart_tool/package_config.json',
    jsonEncode({
      'configVersion': 2,
      'packages': [
        for (final MapEntry(:key, :value) in packages.entries)
          {
            'name': key,
            'rootUri': '../$value',
            'packageUri': 'lib/',
            'languageVersion': '3.12',
          },
      ],
    }),
  );
  final result = await findUnusedDart(
    root.path,
    sdkPath: '${Platform.environment['FLUTTER_ROOT']}/bin/cache/dart-sdk',
  );
  return [for (final finding in result.unused) finding.name];
}
