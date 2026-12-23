import 'dart:io';

import 'package:catch_pages/event/widgets/event_booking_dock.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/goldens/golden_pump.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_golden_test_core/widgetbook_golden_test_core.dart';
import 'package:widgetbook_workspace/events/catalog/booking.dart';
import 'package:widgetbook_workspace/main.directories.g.dart';
import 'package:widgetbook_workspace/primitives/notice_provider_use_cases.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

import 'support/triage_inventory.dart';

// These ids select generated use cases; they do not redeclare component states.
/// Cases that draw bundled images, precached so the golden pins the picture
/// rather than an unloaded frame: the fixture photo, and the flag the country
/// list draws in a standalone dial-code picker.
const _fixturePhoto = AssetImage('assets/fixtures/club_hero_portrait.jpg');
const _precachedImages = <String, List<ImageProvider>>{
  'Core primitives/Media/CatchHeroImage/Contract states': [_fixturePhoto],
  'Core primitives/Media/CatchPhotoGridTile/Contract states': [_fixturePhoto],
  'Core primitives/Media/CatchMediaTile/Contract states': [_fixturePhoto],
  'Core primitives/Inputs/CatchFieldCountryCodePicker/Contract states': [
    AssetImage('flags/in.png', package: 'country_code_picker'),
  ],
};

const _referenceCases = <String, String>{
  'Core catalog/Menus/CatchMenuRow/Catalog states': 'menu_row',
  'Core catalog/Typography/CatchMetadataText/Catalog states': 'mono_label',
  'Core catalog/Inputs/CatchControlSurface/Catalog states': 'control_shell',
  'Core catalog/Navigation/CatchPageIndicator/Catalog states': 'page_dots',
  'Core catalog/Data display/CatchMetricTile/Catalog states': 'stat_column',
  'Core catalog/Data display/CatchMetaRow/Group states': 'meta_dot_row',
  'Core catalog/Sheets and footers/CatchSheetDragIndicator/Catalog states':
      'bottom_sheet_grabber',
  'Core catalog/Icon atoms/CatchIconTile/Catalog states': 'icon_tile',
};

String _annotationKey(Map<String, Object?> row) {
  final type = (row['type'] as String).replaceFirst(RegExp(r'<.*>'), '');
  return [row['file'], row['builder'], type, row['name']].join(':');
}

List<Map<String, Object?>> _inventoryRows(Object? value) {
  return (value! as List<Object?>)
      .map((row) => (row! as Map<Object?, Object?>).cast<String, Object?>())
      .toList();
}

final _repoRoot = File('lib/main.directories.g.dart').existsSync() ? '..' : '.';

/// The designated cases, each mapped to whether it also renders at scale 2.0,
/// and the `@widgetbook.UseCase` rows that join no generated registration.
({Map<String, bool> designations, List<String> unjoined})
_coreGoldenDesignations() {
  final inventory = readWidgetbookInventory(repoRoot: _repoRoot);
  final registrations = {
    for (final row in _inventoryRows(inventory['generated']))
      _annotationKey(row): '${row['path']}/${row['name']}',
  };
  final cases = _inventoryRows(inventory['cases']);
  return (
    designations: {
      for (final row in cases)
        if (row['typeFile'] is String &&
            _isGoldenSource(row['typeFile'] as String) &&
            registrations.containsKey(_annotationKey(row)))
          registrations[_annotationKey(row)]!:
              (row['file'] as String).startsWith(
                'widgetbook/lib/primitives/',
              ) ||
              (row['file'] as String).startsWith('widgetbook/lib/geometry/'),
    },
    unjoined: [
      for (final row in cases)
        if (!registrations.containsKey(_annotationKey(row)))
          '${row['file']}:${row['line']} ${row['name']}',
    ],
  );
}

const _baselineRoot = 'test/goldens/baseline/widgetbook';
final _baselineName = RegExp(
  r'^([^@.]+)(@2\.0)?(?:\.page-([1-9][0-9]*))?\.(light|dark)\.png$',
);

/// What is wrong with the committed Widgetbook baselines: a file that belongs
/// to no designated case, or to a scale its case does not render, and a set
/// with light but not dark, pages with a gap, or 2.0 without 1.0. A new case
/// may have no baselines yet; the macOS lane renders them.
List<String> _baselineProblems(Map<String, bool> designations) {
  final rendersDouble = {
    for (final MapEntry(:key, :value) in designations.entries)
      _corpusStem(key): value,
  };
  final root = Directory('$_repoRoot/$_baselineRoot');
  final problems = <String>[];
  // Each stem and scale, to the frames it has in each theme: '' for one
  // frame, or a page number.
  final frames = <String, Map<String, Set<String>>>{};
  for (final file in root.listSync(recursive: true).whereType<File>()) {
    final relative = file.path
        .substring(root.path.length + 1)
        .replaceAll(r'\', '/');
    if (relative.split('/').last.startsWith('.')) continue;
    final match = _baselineName.firstMatch(relative);
    if (match == null) {
      problems.add(
        '$relative is not named <stem>[@2.0][.page-N].<light|dark>.png.',
      );
      continue;
    }
    final stem = match[1]!;
    final doubled = match[2] != null;
    final hasDouble = rendersDouble[stem];
    if (hasDouble == null) {
      problems.add('$relative belongs to no designated case.');
    } else if (doubled && !hasDouble) {
      problems.add(
        '$relative is at scale 2.0, which its case does not render.',
      );
    } else {
      frames
          .putIfAbsent(
            doubled ? '$stem@2.0' : stem,
            () => {'light': {}, 'dark': {}},
          )[match[4]!]!
          .add(match[3] ?? '');
    }
  }
  for (final MapEntry(key: variant, value: themes) in frames.entries) {
    final light = themes['light']!;
    final dark = themes['dark']!;
    String frameList(Set<String> set) => set.isEmpty
        ? 'none'
        : (set.toList()..sort())
              .map((page) => page.isEmpty ? 'one frame' : 'page $page')
              .join(', ');
    if (light.length != dark.length || !light.containsAll(dark)) {
      problems.add(
        '$variant has light ${frameList(light)} but dark ${frameList(dark)}.',
      );
    }
    final all = {...light, ...dark};
    final pages = all.where((page) => page.isNotEmpty).map(int.parse).toSet();
    if (pages.isNotEmpty && all.contains('')) {
      problems.add('$variant has both one frame and pages.');
    } else if (pages.isNotEmpty &&
        !List.generate(
          pages.length,
          (index) => index + 1,
        ).every(pages.contains)) {
      problems.add(
        '$variant has pages ${(pages.toList()..sort()).join(', ')}, not 1 to ${pages.length}.',
      );
    }
    if (variant.endsWith('@2.0') &&
        !frames.containsKey(variant.substring(0, variant.length - 4))) {
      problems.add('$variant has no scale 1.0 baselines.');
    }
  }
  return problems..sort();
}

bool _isGoldenSource(String path) =>
    isAppSharedWidgetSource(path) ||
    path.startsWith('packages/platform/lib/riverpod_ui/') ||
    path.startsWith('packages/catch_ui/lib/src/primitives/') ||
    path.startsWith('packages/catch_ui/lib/src/components/') ||
    path.startsWith('packages/catch_ui/lib/src/patterns/');

String _corpusStem(String id) {
  final legacy = _referenceCases[id];
  if (legacy != null) return legacy;
  var hash = 0x811c9dc5;
  for (final unit in id.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  final slug = id
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final tail = slug.length <= 96 ? slug : slug.substring(slug.length - 96);
  return 'corpus/${tail}_${hash.toRadixString(16).padLeft(8, '0')}';
}

void main() {
  final (designations: coreGoldenDesignations, :unjoined) =
      _coreGoldenDesignations();
  final coreGoldenIds = coreGoldenDesignations.keys.toSet();
  final renderer = _CatchGoldenRenderer(coreGoldenDesignations);
  WidgetbookGoldenTestGenerator(
    properties: WidgetbookGoldenTestsProperties(),
    renderer: renderer,
  ).generate(nodes: directories, goldenSnapshotsOutputPath: '');

  test('generator visits every registered case and every designation once', () {
    final source = File('lib/main.directories.g.dart').readAsStringSync();
    final registered = RegExp(
      r'_widgetbook\.WidgetbookUseCase\(',
    ).allMatches(source).length;
    expect(registered, greaterThan(0));
    expect(renderer.visited.length, registered);
    expect(renderer.visited.toSet().length, registered);
    expect(
      unjoined,
      isEmpty,
      reason:
          'Each @widgetbook.UseCase must join a generated registration; '
          'rerun (cd widgetbook && dart run build_runner build).',
    );
    expect(renderer.selected, unorderedEquals(coreGoldenIds));
    expect(
      coreGoldenIds.map(_corpusStem).toSet(),
      hasLength(coreGoldenIds.length),
    );
    // The committed baselines are the reviewed designation inventory: a case
    // that stops being designated leaves baselines this rejects, so removing
    // one on purpose means deleting its files, which the diff shows.
    expect(
      _baselineProblems(coreGoldenDesignations),
      isEmpty,
      reason: 'Under $_baselineRoot.',
    );
  });

  testWidgets('booking dock catalog mounts the production state surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: WidgetbookCaseScope(builder: eventDetailBookingDockStates),
        ),
      ),
    );
    final docks = tester.widgetList<EventBookingDock>(
      find.byType(EventBookingDock),
    );
    expect(docks.map((dock) => dock.label), [
      'Sign in to book',
      'Book event',
      'Join event',
      'Join event',
      'Join waitlist',
      'Accept your place',
      'Paid booking unavailable',
    ]);
    expect(
      docks
          .where((dock) => dock.onPressed == null && !dock.isLoading)
          .single
          .label,
      'Paid booking unavailable',
    );
  });

  testWidgets('shared viewport preserves fixed and natural width contracts', (
    tester,
  ) async {
    const contentKey = ValueKey('viewport-contract-content');
    for (final (available, requested, expected) in [
      (600.0, 100.0, 100.0),
      (600.0, 500.0, 390.0),
      (200.0, 500.0, 200.0),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Center(
            child: SizedBox(
              width: available,
              height: 500,
              child: WidgetbookViewportFrame.constrainedDevice(
                size: const Size(390, 300),
                child: SizedBox(key: contentKey, width: requested),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(contentKey)), Size(expected, 300));
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const WidgetbookViewportFrame.device(
          size: Size(390, 300),
          child: SizedBox(key: contentKey, width: 100),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(contentKey)), const Size(390, 300));
  });

  testWidgets('shared sheet preserves width limits and bottom alignment', (
    tester,
  ) async {
    const contentKey = ValueKey('sheet-contract-content');
    for (final (available, expected) in [(600.0, 390.0), (200.0, 200.0)]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Center(
            child: SizedBox(
              width: available,
              height: 600,
              child: const WidgetbookViewportFrame.constrainedSheet(
                size: Size(390, 560),
                child: SizedBox(key: contentKey, width: 120, height: 80),
              ),
            ),
          ),
        ),
      );
      final frame = find.descendant(
        of: find.byType(WidgetbookViewportFrame),
        matching: find.byType(ClipRRect),
      );
      expect(tester.getSize(frame), Size(expected, 560));
      final content = tester.getRect(find.byKey(contentKey));
      expect(content.size, const Size(120, 80));
      expect(content.bottom, tester.getRect(frame).bottom);
      expect(content.center.dx, tester.getRect(frame).center.dx);
    }
  });

  testWidgets('shared scope preserves theme, scale and knob defaults', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: WidgetbookCaseScope(
            builder: (context) {
              expect(Theme.of(context).brightness, Brightness.dark);
              expect(MediaQuery.textScalerOf(context).scale(1), 2);
              final label = context.knobs.string(
                label: 'label',
                initialValue: 'Catch',
              );
              return Text(label);
            },
          ),
        ),
      ),
    );
    expect(find.text('Catch'), findsOneWidget);
  });
  testWidgets('published notice survives golden motion and viewport settings', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 1400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: TickerMode(
              enabled: false,
              child: Scaffold(
                body: Builder(
                  builder: (_) => WidgetbookFixtureScope(
                    overrides: const [],
                    child: WidgetbookCaseScope(
                      key: UniqueKey(),
                      builder: noticeProviderStates,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.text('Preferences saved'), findsOneWidget);

    tester.view.physicalSize = const Size(440, 1000);
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsOneWidget);
  });
}

/// Adopt the maintained traversal/generator, adapting only rendering to Catch.
/// Every designated case is rebuilt under each theme by matchCatchGolden.
class _CatchGoldenRenderer implements WidgetbookGoldenRenderer {
  _CatchGoldenRenderer(this.designations);

  final Map<String, bool> designations;
  Set<String> get designatedIds => designations.keys.toSet();
  final visited = <String>[];
  final selected = <String>[];

  @override
  void renderSimpleGoldenTest({
    required WidgetbookUseCase useCase,
    required String goldenPath,
    required WidgetbookGoldenTestsProperties properties,
    required bool skip,
    WidgetbookGoldenTestBuilder? goldenTestBuilder,
  }) {
    final id = '$goldenPath/${useCase.name}'.replaceFirst(RegExp(r'^/'), '');
    visited.add(id);
    if (!designatedIds.contains(id)) return;
    final stem = _corpusStem(id);
    if (skip || goldenTestBuilder != null) {
      throw StateError(
        'Designated case needs explicit Catch rendering support: $id',
      );
    }
    selected.add(id);
    final scales = designations[id]! ? const [1.0, 2.0] : const [1.0];
    for (final scale in scales) {
      testWidgets('$id at scale $scale', (tester) async {
        final preservesReference =
            _referenceCases.containsKey(id) &&
            (scale == 1 || stem == 'mono_label');
        await goldenTestZoneRunner(
          properties: properties,
          testBody: () => matchCatchGolden(
            tester,
            'widgetbook/$stem${scale == 1 ? '' : '@2.0'}',
            size: Size(440, preservesReference ? 1000 : 1400),
            textScale: scale,
            precache: _precachedImages[id] ?? const [],
            fitContentKey: preservesReference
                ? null
                : widgetbookCatalogContentKey,
            fitFirstScrollable: !preservesReference,
            builder: (_) => WidgetbookFixtureScope(
              overrides: const [],
              child: WidgetbookCaseScope(
                // A fresh scope for each light/dark render resets knob state.
                key: UniqueKey(),
                builder: useCase.builder,
              ),
            ),
          ),
        );
      });
    }
  }

  @override
  void renderGoldenPlayActionTest({
    required WidgetbookUseCase useCase,
    required String goldenPath,
    required WidgetbookGoldenTestsProperties properties,
    required GoldenPlayAction action,
    required bool skip,
    WidgetbookGoldenTestBuilder? goldenTestBuilder,
  }) {
    if (designatedIds.contains(
      '$goldenPath/${useCase.name}'.replaceFirst(RegExp(r'^/'), ''),
    )) {
      throw UnsupportedError(
        'Reference slice does not designate play actions.',
      );
    }
  }
}
