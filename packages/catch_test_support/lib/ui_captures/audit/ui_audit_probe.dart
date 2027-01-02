// The measuring probe behind `node tool/ui_capture/audit/run.mjs`. It renders
// captures from a catalog and writes, per screen and width, what is on the
// page: every text run, painted box and Catch kit piece (with its options and
// rect), the text that does not fit, layout errors and a PNG. The Node side
// scores those measurements; nothing here judges them.
//
// Kit widget options are read by name from whichever Catch widget declares
// them, so this file reads widget fields dynamically.
// ignore_for_file: avoid_dynamic_calls
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_health.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The safe area the audit gives every phone width, as the prototype did.
const _phoneSafeArea = EdgeInsets.only(top: 44, bottom: 32);

/// Where a macOS machine keeps its native iOS system font. Used when present
/// so text measures as it does on a phone; never bundled or copied.
const _nativeIosFont = '/System/Library/Fonts/SFNS.ttf';

/// Registers one test per capture and width. Configuration comes from the
/// environment the Node runner sets:
///
/// - `UI_AUDIT_OUT`: the run directory; screens go under `screens/<id>/`.
/// - `UI_AUDIT_IDS`: comma-separated capture ids, empty for every id.
/// - `UI_AUDIT_PHONE`: phone sizes as `390x812,320x568`.
/// - `UI_AUDIT_WIDE_MIN`: entries whose own device is at least this wide
///   render once at their own size instead of at the phone sizes.
/// - `UI_AUDIT_TEXT_SCALE`, `UI_AUDIT_DPR`: text scale and PNG pixel ratio.
/// - `UI_AUDIT_FULL_PAGE` (`1`/`0`) and `UI_AUDIT_MAX_HEIGHT`: full-page
///   rendering and its height cap, in points.
void runUiAuditProbe({
  required Iterable<String> Function() catalogIds,
  required ScreenCaptureEntry Function(String id) find,
}) {
  final env = Platform.environment;
  final outPath = env['UI_AUDIT_OUT'];
  if (outPath == null || outPath.isEmpty) {
    throw StateError(
      'UI_AUDIT_OUT is not set; run tool/ui_capture/audit/run.mjs.',
    );
  }
  final out = Directory(outPath)..createSync(recursive: true);
  final requested = (env['UI_AUDIT_IDS'] ?? '')
      .split(',')
      .map((id) => id.trim())
      .where((id) => id.isNotEmpty)
      .toList();
  final ids = requested.isEmpty
      ? LinkedHashSet<String>.of(catalogIds()).toList()
      : requested;
  final phones = _parseSizes(env['UI_AUDIT_PHONE'] ?? '390x812,320x568');
  final wideMin = double.parse(env['UI_AUDIT_WIDE_MIN'] ?? '600');
  final textScale = double.parse(env['UI_AUDIT_TEXT_SCALE'] ?? '1.0');
  final pixelRatio = double.parse(env['UI_AUDIT_DPR'] ?? '1.0');
  final fullPage = env['UI_AUDIT_FULL_PAGE'] != '0';
  final platform = switch (env['UI_AUDIT_PLATFORM'] ?? 'ios') {
    'ios' => TargetPlatform.iOS,
    'android' => TargetPlatform.android,
    final other => throw ArgumentError.value(other, 'UI_AUDIT_PLATFORM'),
  };
  final maxHeight = double.parse(env['UI_AUDIT_MAX_HEIGHT'] ?? '10000');

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await loadCatchTestFonts(
      nativeIosFontPath: File(_nativeIosFont).existsSync()
          ? _nativeIosFont
          : null,
    );
  });

  final listing = <Map<String, Object?>>[];
  for (final id in ids) {
    final ScreenCaptureEntry entry;
    try {
      entry = find(id);
    } catch (error) {
      listing.add({
        'id': id,
        'kind': 'unknown',
        'error': '$error'.split('\n').first,
      });
      continue;
    }
    final own = entry.device.size;
    final base = <String, Object?>{
      'id': id,
      'routeIds': entry.routeIds,
      'device': {'id': entry.device.id, 'w': own.width, 'h': own.height},
    };
    if (entry.fragment != null) {
      // A fragment is a cut-out of a screen another entry already renders.
      listing.add({...base, 'kind': 'fragment', 'variants': const <String>[]});
      continue;
    }
    final wide = own.width >= wideMin;
    final variants = wide
        ? [_Variant('wide', own, entry.device.safeArea)]
        : [
            for (final size in phones)
              _Variant(size.width.toInt().toString(), size, _phoneSafeArea),
          ];
    listing.add({
      ...base,
      'kind': wide ? 'wide' : 'phone',
      'variants': [for (final v in variants) v.label],
    });
    for (final variant in variants) {
      testWidgets(
        'ui audit $id @${variant.label}',
        (tester) => _auditOne(
          tester,
          entry: entry,
          variant: variant,
          out: out,
          textScale: textScale,
          pixelRatio: pixelRatio,
          fullPage: fullPage,
          maxHeight: maxHeight,
        ),
        variant: TargetPlatformVariant.only(platform),
        timeout: const Timeout(Duration(minutes: 4)),
      );
    }
  }
  File('${out.path}/catalog.json').writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert({
      'textScale': textScale,
      'pixelRatio': pixelRatio,
      'platform': platform.name,
      'fullPage': fullPage,
      'maxHeight': maxHeight,
      'wideMinWidth': wideMin,
      'phones': [
        for (final s in phones) [s.width, s.height],
      ],
      'entries': listing,
    }),
  );
}

class _Variant {
  const _Variant(this.label, this.size, this.safeArea);

  final String label;
  final Size size;
  final EdgeInsets safeArea;
}

List<Size> _parseSizes(String value) => [
  for (final part in value.split(',').where((p) => p.trim().isNotEmpty))
    Size(double.parse(part.split('x')[0]), double.parse(part.split('x')[1])),
];

class _AuditError {
  _AuditError(this.message, this.pass, this.box);

  final String message;
  final int pass;
  final RenderBox? box;
  List<num>? rect;
}

/// Renders one capture at one width. The first pass renders the real
/// viewport. When the page's main vertical scroll view has more to show, the
/// screen is rendered again that much taller, until nothing is left to scroll,
/// the scroll view stops growing with the screen, or the height cap is hit.
/// The last pass is the one measured and saved.
Future<void> _auditOne(
  WidgetTester tester, {
  required ScreenCaptureEntry entry,
  required _Variant variant,
  required Directory out,
  required double textScale,
  required double pixelRatio,
  required bool fullPage,
  required double maxHeight,
}) async {
  final dir = Directory('${out.path}/screens/${entry.id}')
    ..createSync(recursive: true);
  final render = Directory('${dir.path}/_render_${variant.label}');
  final fold = variant.size.height;
  final width = variant.size.width;
  final errors = <_AuditError>[];
  var pass = 0;
  // A capture with a text size of its own keeps it, on top of the run's.
  final scale = textScale * entry.textScale;
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (errors.length >= 20) return;
    errors.add(
      _AuditError(
        details.exceptionAsString().split('\n').first.trim(),
        pass,
        _errorBox(details),
      ),
    );
  };

  var row = <String, Object?>{};
  CaptureHealth? health;
  var fit = <String, Object?>{};
  final passes = <Map<String, Object?>>[];
  var height = fold;
  String? stop;
  var settle = false;
  try {
    for (pass = 1; pass <= 5; pass++) {
      final device = CaptureDevice(
        id: 'ui-audit-${variant.label}',
        size: Size(width, height),
        safeArea: variant.safeArea,
      );
      var extent = 0.0;
      await captureCatchWidget(
        tester,
        id: variant.label,
        builder: entry.builder,
        drive: (t) async {
          if (entry.drive != null) await entry.drive!(t);
          final page = Size(width, height);
          extent = _scrollExtent(t, page);
          row = <String, Object?>{'w': width, 'h': fold};
          _collect(t, row);
          fit = _inspect(t, page);
          for (final e in errors) {
            e.rect ??= e.box == null ? null : _rect(e.box!);
          }
        },
        cleanup: entry.cleanup,
        device: device,
        pixelRatio: pixelRatio,
        textScale: scale,
        disableAnimations: entry.disableAnimations,
        includeOverlays: entry.includeOverlays,
        outputDirectory: render,
        precache: entry.precache,
        providerOverrides: entry.providerOverrides,
        themes: const [CaptureTheme.light],
        onHealth: (seen) => health = seen,
      );
      // What each pass measured, so a run shows what the taller render added.
      passes.add({
        'height': height,
        'scrollLeft': extent.isFinite ? extent : -1,
        'texts': (row['texts'] as List?)?.length ?? 0,
        'pieces': (row['pieces'] as List?)?.length ?? 0,
      });
      if (settle || !fullPage || extent <= 1) break;
      if (passes.length >= 2 &&
          extent >= (passes[passes.length - 2]['scrollLeft']! as num) - 1) {
        // The scroll view kept its size when the screen grew: a fixed-height
        // list or a sheet. Render the previous height once more and stop.
        height = passes[passes.length - 2]['height']! as double;
        stop = 'scroll view does not grow with the screen';
        settle = true;
        continue;
      }
      if (pass >= 4) {
        stop = 'more to scroll after 4 passes';
        break;
      }
      final next = math.min(
        maxHeight,
        height + (extent.isFinite ? extent.ceilToDouble() : maxHeight),
      );
      if (next <= height) {
        stop = 'height cap $maxHeight reached';
        break;
      }
      height = next;
    }
  } catch (error) {
    row['threw'] = '$error'.split('\n').first;
  } finally {
    FlutterError.onError = previousOnError;
  }
  while (tester.takeException() != null) {}

  final png = File('${render.path}/${variant.label}/light.png');
  if (png.existsSync()) png.copySync('${dir.path}/${variant.label}.png');
  if (render.existsSync()) render.deleteSync(recursive: true);

  final pageH = passes.isEmpty ? fold : passes.last['height']! as double;
  row['variant'] = variant.label;
  row['fold'] = fold;
  row['pageH'] = pageH;
  row['textScale'] = scale;
  if (entry.textScale != 1) row['largeText'] = true;
  row['passes'] = passes;
  if (stop != null) row['fullPageStop'] = stop;
  if (health?.cutOff ?? false) row['cutOff'] = true;
  if (health?.error case (:final widgets, :final reads)?) {
    row['errorState'] = {'widgets': widgets, 'reads': reads};
  }
  File('${dir.path}/${variant.label}.json').writeAsStringSync(jsonEncode(row));

  final seen = <String>{};
  fit['errors'] = [
    for (final e in errors)
      if (seen.add(e.message))
        {
          'kind': e.message.contains('overflowed') ? 'overflow' : 'error',
          't': e.message,
          'pass': e.pass,
          'r': e.rect,
        },
  ];
  File(
    '${dir.path}/${variant.label}.fit.json',
  ).writeAsStringSync(jsonEncode(fit));
}

/// The render box an error report names, such as the overflowing flex.
RenderBox? _errorBox(FlutterErrorDetails details) {
  try {
    for (final node
        in details.informationCollector?.call() ?? const <DiagnosticsNode>[]) {
      if (node is DiagnosticsProperty && node.value is RenderBox) {
        return node.value as RenderBox;
      }
    }
  } catch (_) {}
  return null;
}

/// How much further the page's main vertical scroll view scrolls: the one
/// with the tallest on-screen viewport, ignoring offstage tabs.
double _scrollExtent(WidgetTester tester, Size page) {
  var bestViewport = 0.0;
  var extent = 0.0;
  final bounds = Offset.zero & page;
  for (final element
      in find.byType(Scrollable, skipOffstage: false).evaluate()) {
    final state = (element as StatefulElement).state;
    if (state is! ScrollableState) continue;
    final position = state.position;
    if (position.axis != Axis.vertical ||
        !position.hasContentDimensions ||
        !position.hasViewportDimension) {
      continue;
    }
    final ro = element.renderObject;
    if (ro is! RenderBox || !_onstage(ro)) continue;
    final rect = _rect(ro);
    if (rect == null) continue;
    final r = Rect.fromLTWH(
      rect[0].toDouble(),
      rect[1].toDouble(),
      rect[2].toDouble(),
      rect[3].toDouble(),
    );
    if (!r.overlaps(bounds)) continue;
    final viewport = position.viewportDimension;
    final left = position.maxScrollExtent - position.pixels;
    if (viewport > bestViewport + 0.5 ||
        (viewport >= bestViewport - 0.5 && left > extent)) {
      bestViewport = math.max(bestViewport, viewport);
      extent = left;
    }
  }
  return math.max(0, extent);
}

bool _onstage(RenderObject ro) {
  RenderObject? node = ro;
  while (node != null) {
    if (node is RenderOffstage && node.offstage) return false;
    node = node.parent;
  }
  return true;
}

/// Whether [el] keeps its subtree from being painted: offstage, fully
/// transparent, or a hidden [Visibility] that keeps its size or state.
bool _hides(Element el) {
  final w = el.widget;
  if (w is Visibility) return !w.visible;
  if (el is! RenderObjectElement) return false;
  final ro = el.renderObject;
  return switch (ro) {
    RenderOffstage() => ro.offstage,
    RenderOpacity() => ro.opacity == 0,
    RenderAnimatedOpacityMixin() => ro.opacity.value == 0,
    _ => false,
  };
}

String _hex(Color? c) =>
    c == null ? '' : c.toARGB32().toRadixString(16).padLeft(8, '0');

List<num>? _rect(RenderObject ro) {
  if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
  try {
    final r = MatrixUtils.transformRect(
      ro.getTransformTo(null),
      Offset.zero & ro.size,
    );
    if (!r.isFinite) return null;
    return [r.left.round(), r.top.round(), r.width.round(), r.height.round()];
  } catch (_) {
    return null;
  }
}

String? _prop(dynamic w, String name) {
  try {
    final Object? v = switch (name) {
      'variant' => w.variant,
      'size' => w.size,
      'tone' => w.tone,
      'emphasis' => w.emphasis,
      'gap' => w.gap,
      'kind' => w.kind,
      'style' => w.style,
      'role' => w.role,
      'density' => w.density,
      'title' => w.title,
      'label' => w.label,
      'onPressed' => w.onPressed == null ? 'off' : 'on',
      'onTap' => w.onTap == null ? 'off' : 'on',
      'selected' => w.selected,
      'fullWidth' => w.fullWidth,
      'radius' => w.radius,
      'borderRole' => w.borderRole,
      'block' => w.block,
      'direction' => w.direction,
      _ => null,
    };
    if (v == null) return null;
    final s = '$v';
    if (s.startsWith('Instance of') || s.length > 60) return null;
    return s.contains('.') &&
            !s.contains(' ') &&
            !RegExp(r'^[\d.]+$').hasMatch(s)
        ? s.split('.').last
        : s;
  } catch (_) {
    return null;
  }
}

const _props = [
  'variant', 'size', 'tone', 'emphasis', 'gap', 'kind', 'style', 'role', //
  'density', 'title', 'label', 'onPressed', 'onTap', 'selected', 'fullWidth',
  'radius', 'borderRole', 'block', 'direction',
];

/// The shadows that lift a box off the page. One with no blur and no offset is
/// a ring around it: the focus ring, or a pulse.
int _castShadows(List<BoxShadow>? shadows) =>
    shadows?.where((s) => s.blurRadius > 0 || s.offset != Offset.zero).length ??
    0;

double? _radius(BorderRadiusGeometry? g) {
  if (g == null) return 0;
  final r = g.resolve(TextDirection.ltr);
  final v = [r.topLeft.x, r.topRight.x, r.bottomLeft.x, r.bottomRight.x]
    ..sort();
  return v.last; // the largest corner; zero corners on one side are edges
}

final _source = InspectorSerializationDelegate(
  service: WidgetInspectorService.instance,
);
final _screenSource = RegExp(
  r'/((?:apps/\w+|packages/catch_(?:pages|live|programmes|forms))/lib/.*)$',
);

/// The file and line in a screen that put [el] on the page: of the widgets
/// around it, the nearest one a screen makes itself.
String? _placeOf(Element el) {
  String? place;
  bool read(Element element) {
    final Object? made = element.toDiagnosticsNode().toJsonMap(
      _source,
    )['creationLocation'];
    if (made case {'file': final String file, 'line': final int line}) {
      final path = _screenSource.firstMatch(file)?.group(1);
      if (path != null) place = '$path:$line';
    }
    return place == null;
  }

  if (read(el)) el.visitAncestorElements(read);
  return place;
}

/// Every text run, painted box and Catch kit piece in the tree, with rects in
/// page points. The same shape as the design review's rule probe. What nothing
/// paints carries `hid`.
void _collect(WidgetTester tester, Map<String, Object?> row) {
  final texts = <Object?>[];
  final boxes = <Object?>[];
  final pieces = <Object?>[];
  final chainIds = <int>[];
  var nextId = 0;
  var hidden = 0;

  void add(List<Object?> to, Map<String, Object?> what) =>
      to.add(hidden > 0 ? {...what, 'hid': true} : what);

  void visit(Element el) {
    final w = el.widget;
    final name = w.runtimeType.toString().replaceAll(RegExp(r'<.*>$'), '');
    var pushed = false;
    final hides = _hides(el);
    if (hides) hidden++;
    if (name.startsWith('Catch') && !name.startsWith('_')) {
      final ro = el.renderObject;
      final rect = ro == null ? null : _rect(ro);
      final id = nextId++;
      final p = <String, Object?>{
        'i': id,
        'n': name,
        'p': chainIds.isEmpty ? -1 : chainIds.last,
        'r': rect,
      };
      for (final k in _props) {
        final v = _prop(w, k);
        if (v != null) p[k] = v;
      }
      add(pieces, p);
      chainIds.add(id);
      pushed = true;
    }
    if (el is RenderObjectElement) {
      final ro = el.renderObject;
      final owner = chainIds.isEmpty ? -1 : chainIds.last;
      if (ro is RenderParagraph) {
        final rect = _rect(ro);
        final text = ro.text
            .toPlainText(includeSemanticsLabels: false)
            .replaceAll('\n', ' ');
        TextStyle? st = ro.text.style;
        if (st == null && ro.text is TextSpan) {
          final kids = (ro.text as TextSpan).children;
          if (kids != null && kids.isNotEmpty) st = kids.first.style;
        }
        if (rect != null && text.trim().isNotEmpty && st != null) {
          final family = st.fontFamily ?? '';
          final icon =
              family.toLowerCase().contains('phosphor') ||
              family.toLowerCase().contains('icon') ||
              text.runes.every((r) => r >= 0xE000);
          var wght = st.fontWeight?.value ?? 400;
          for (final fv in st.fontVariations ?? const <FontVariation>[]) {
            if (fv.axis == 'wght') wght = fv.value.round();
          }
          if (!icon) {
            add(texts, {
              'o': owner,
              'r': rect,
              's': st.fontSize,
              'w': wght,
              'f': family,
              'c': _hex(st.color),
              'h': st.height,
              'ls': st.letterSpacing,
              'lines': ro.maxLines,
              't': text.length > 60 ? '${text.substring(0, 60)}…' : text,
            });
          }
        }
      } else if (ro is RenderDecoratedBox) {
        final rect = _rect(ro);
        final dec = ro.decoration;
        if (rect != null && rect[2] > 0 && rect[3] > 0) {
          if (dec is BoxDecoration) {
            final b = dec.border;
            double bw = 0;
            var bc = '';
            var sides = 0;
            if (b is Border) {
              for (final s in [b.top, b.right, b.bottom, b.left]) {
                if (s.style != BorderStyle.none && s.width > 0) {
                  sides++;
                  bw = s.width;
                  bc = _hex(s.color);
                }
              }
            }
            final has =
                dec.color != null && dec.color!.a > 0 ||
                dec.gradient != null ||
                sides > 0 ||
                (dec.boxShadow?.isNotEmpty ?? false) ||
                dec.image != null;
            if (has) {
              // A page's own boxes, which are the ones that can nest.
              final at = rect[2] >= 120 && rect[3] >= 44 && dec.color != null
                  ? _placeOf(el)
                  : null;
              add(boxes, {
                'o': owner,
                'at': ?at,
                'r': rect,
                'k': ro.position == DecorationPosition.foreground ? 'fg' : 'bg',
                'c': _hex(dec.color),
                'g': dec.gradient != null,
                'img': dec.image != null,
                'rad': dec.shape == BoxShape.circle
                    ? -1
                    : _radius(dec.borderRadius),
                'bw': bw,
                'bs': sides,
                'bc': bc,
                'sh': _castShadows(dec.boxShadow),
              });
            }
          } else if (dec is ShapeDecoration) {
            final sh = dec.shape;
            double? rad;
            double bw = 0;
            var bc = '';
            if (sh is RoundedRectangleBorder) {
              rad = _radius(sh.borderRadius);
              bw = sh.side.style == BorderStyle.none ? 0 : sh.side.width;
              bc = _hex(sh.side.color);
            } else if (sh is StadiumBorder) {
              rad = 9999;
              bw = sh.side.style == BorderStyle.none ? 0 : sh.side.width;
              bc = _hex(sh.side.color);
            } else if (sh is CircleBorder) {
              rad = -1;
            }
            add(boxes, {
              'o': owner,
              'r': rect,
              'k': 'shape:${sh.runtimeType}',
              'c': _hex(dec.color),
              'g': dec.gradient != null,
              'rad': rad,
              'bw': bw,
              'bs': bw > 0 ? 4 : 0,
              'bc': bc,
              'sh': _castShadows(dec.shadows),
            });
          }
        }
      } else if (ro is RenderPhysicalModel) {
        final rect = _rect(ro);
        if (rect != null && (ro.color.a > 0 || ro.elevation > 0)) {
          add(boxes, {
            'o': owner,
            'r': rect,
            'k': 'physical',
            'c': _hex(ro.color),
            'rad': ro.shape == BoxShape.circle ? -1 : _radius(ro.borderRadius),
            'bw': 0,
            'bs': 0,
            'sh': ro.elevation > 0 ? 1 : 0,
          });
        }
      } else if (ro is RenderPhysicalShape) {
        final rect = _rect(ro);
        if (rect != null && (ro.color.a > 0 || ro.elevation > 0)) {
          double? rad;
          double bw = 0;
          var bc = '';
          final cl = ro.clipper;
          if (cl is ShapeBorderClipper) {
            final sh = cl.shape;
            if (sh is RoundedRectangleBorder) {
              rad = _radius(sh.borderRadius);
              bw = sh.side.style == BorderStyle.none ? 0 : sh.side.width;
              bc = _hex(sh.side.color);
            } else if (sh is StadiumBorder) {
              rad = 9999;
            } else if (sh is CircleBorder) {
              rad = -1;
            }
          }
          add(boxes, {
            'o': owner,
            'r': rect,
            'k': 'physicalShape',
            'c': _hex(ro.color),
            'rad': rad,
            'bw': bw,
            'bs': bw > 0 ? 4 : 0,
            'bc': bc,
            'sh': ro.elevation > 0 ? 1 : 0,
          });
        }
      } else if (ro is RenderClipRRect) {
        final rect = _rect(ro);
        if (rect != null) {
          add(boxes, {
            'o': owner,
            'r': rect,
            'k': 'clip',
            'c': '',
            'rad': _radius(ro.borderRadius),
            'bw': 0,
            'bs': 0,
            'sh': 0,
          });
        }
      }
    }
    el.visitChildren(visit);
    if (pushed) chainIds.removeLast();
    if (hides) hidden--;
  }

  final root = tester.binding.rootElement;
  if (root != null) visit(root);
  row['texts'] = texts;
  row['boxes'] = boxes;
  row['pieces'] = pieces;
}

/// Text cut off by its line limit and words broken across lines, anywhere
/// on the page.
Map<String, Object?> _inspect(WidgetTester tester, Size page) {
  final cut = <Object?>[];
  final broken = <Object?>[];
  final bounds = Offset.zero & page;
  for (final ro in tester.allRenderObjects) {
    if (ro is! RenderParagraph || !ro.attached || !ro.hasSize) continue;
    Rect rect;
    try {
      rect = MatrixUtils.transformRect(
        ro.getTransformTo(null),
        Offset.zero & ro.size,
      );
    } catch (_) {
      continue;
    }
    // A text whose box has collapsed has no place on the page to round.
    if (!rect.isFinite) continue;
    if (!rect.overlaps(bounds) || rect.width < 1 || rect.height < 1) continue;
    final text = ro.text.toPlainText(includeSemanticsLabels: false);
    if (text.trim().isEmpty) continue;
    // Icon fonts and single glyphs are not prose.
    if (text.runes.length <= 2) continue;
    final label = text.replaceAll('\n', ' ');
    final short = label.length > 70 ? '${label.substring(0, 70)}…' : label;
    final r = [
      rect.left.round(),
      rect.top.round(),
      rect.width.round(),
      rect.height.round(),
    ];
    if (ro.didExceedMaxLines) {
      cut.add({'kind': 'cut', 'lines': ro.maxLines ?? 0, 'r': r, 't': short});
      continue;
    }
    for (final m in RegExp(r'[^\s]+').allMatches(text)) {
      final w = m.group(0)!;
      if (w.length < 4 || w.contains(RegExp(r'[/\-.@:_]'))) continue;
      final boxes = ro.getBoxesForSelection(
        TextSelection(baseOffset: m.start, extentOffset: m.end),
      );
      final tops = boxes.map((b) => b.top.round()).toSet();
      if (tops.length > 1) {
        broken.add({'kind': 'broken', 'word': w, 'r': r, 't': short});
        break;
      }
    }
  }
  return {'cut': cut, 'broken': broken};
}
