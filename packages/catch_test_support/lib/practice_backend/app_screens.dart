import 'dart:convert';
import 'dart:io';

import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_discovery/actions/profile_location_initializer.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_pages/frame/app_bootstrap.dart'
    show createCatchAppContainer;
import 'package:catch_pages/frame/app_router_root.dart';
import 'package:catch_pages/frame/routing/router_frame.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/persistence/command_journal_provider.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/persistence/on_device_storage_provider.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_test_support/app_shell/app_shell_test_fakes.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/practice_backend/practice_backend.dart';
import 'package:catch_test_support/practice_backend/practice_firestore.dart';
import 'package:catch_test_support/practice_backend/screen_sweep.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show UniqueKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:riverpod/misc.dart' show ProviderListenable;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

/// Opens every route of an app against the real backend, one test each, as
/// [person]. [part] of [parts] opens its share of them, so that test files
/// can run side by side. [queries] gives a route the rest of its address, and
/// [views] the other endings that show a different screen. A
/// route in [elsewhere] shows something that belongs to someone else, so being
/// refused is right there; crashing or loading for ever is not. See
/// docs/testing/screen_sweep.md.
///
/// `CATCH_SCREENS_ONLY` keeps the routes that contain it, and
/// `CATCH_SCREENS_OUT` names a file that collects what was found, one route
/// per line, instead of failing. `CATCH_SCREENS_TEXT=2` draws text at twice its
/// size, as a reader can ask their phone to.
void sweepAppScreens({
  required AppRole role,
  required ProviderListenable<GoRouter> router,
  required String topology,
  required String person,
  int part = 1,
  int parts = 1,
  Map<String, String> queries = const {},
  Map<String, List<String>> views = const {},
  Set<String> elsewhere = const {},
}) {
  final only = Platform.environment['CATCH_SCREENS_ONLY'];
  final does = (Platform.environment['CATCH_SCREENS_DO'] ?? 'open').split(',');
  final out = Platform.environment['CATCH_SCREENS_OUT'];
  final textSize = double.parse(
    Platform.environment['CATCH_SCREENS_TEXT'] ?? '1',
  );
  final table = jsonDecode(repoFile(topology).readAsStringSync()) as Map;
  final skip = PracticeBackend.emulatorHost == null;
  TestWidgetsFlutterBinding.ensureInitialized();

  final failed = <String>{};
  final unique = <String>{};
  final known = <String, int>{};
  late PracticeBackend backend;
  late FirebaseFirestore firestore;

  setUpAll(() async {
    if (skip) return;
    GoogleMapsFlutterPlatform.instance = _QuietMaps();
    AudioplayersPlatformInterface.instance = _QuietSound();
    GlobalAudioplayersPlatformInterface.instance = _QuietSounds();
    await loadCatchTestFonts();
    backend = await PracticeBackend.start(
      shard: '${role.name}-$person-$part',
      person: person,
    );
    firestore = await usePracticeFirestore(backend);
  });
  tearDownAll(() async {
    if (!skip) await backend.stop();
  });

  final routes = [
    for (final row in (table['routes'] as List).cast<Map>())
      row['path'] as String,
  ];
  for (final route in views.keys) {
    if (!routes.contains(route)) throw StateError('No route $route.');
  }
  final addresses = [
    for (final route in routes) '$route${queries[route] ?? ''}',
    for (final MapEntry(:key, :value) in views.entries)
      for (final view in value) '$key?$view',
  ];
  for (final (at, address) in addresses.indexed) {
    if (at % parts != part - 1) continue;
    final route = address.split('?').first;
    if (only != null && !address.contains(only)) continue;
    testWidgets(address, (tester) async {
      SharedPreferences.setMockInitialValues({});
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      AppConfig.configureEntrypointRole(role);
      addTearDown(AppConfig.resetEntrypointRoleOverrideForTesting);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = textSize;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      // Maps are drawn by the phone, not by Flutter.
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        (call) async => null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/package_info'),
        (call) async => const {
          'appName': 'Sample app',
          'packageName': 'com.example.app',
          'version': '9.9.9',
          'buildNumber': '9999',
        },
      );
      for (final phone in ['method', 'event', 'deviceOrientation']) {
        messenger.setMockMethodCallHandler(
          MethodChannel('dev.steenbakker.mobile_scanner/scanner/$phone'),
          (call) async => call.method == 'state' ? 1 : null,
        );
      }
      messenger.setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/geolocator'),
        (call) async => call.method == 'isLocationServiceEnabled' ? false : 0,
      );
      ImagePickerPlatform.instance = _NoPhotos();
      FilePickerPlatform.instance = _NoFilePicking();
      // Every map drawn in this process takes the next number.
      for (var map = 0; map < 500; map += 1) {
        for (final channel in [
          'plugins.flutter.io/google_maps_$map',
          'flutter/platform_views_$map',
        ]) {
          messenger.setMockMethodCallHandler(
            MethodChannel(channel),
            (call) async => null,
          );
        }
      }

      final missing = <String>[];
      final target = address.replaceAllMapped(RegExp(r':(\w+)'), (match) {
        final id = backend.idFor(match[1]!);
        if (id == null) missing.add(match[1]!);
        return id ?? '';
      });
      expect(missing, isEmpty, reason: 'Give these a sample id.');

      final sweep = ScreenSweep(
        tester,
        backend,
        mayBeRefused: elsewhere.contains(route),
      );

      /// The whole app, new, at this address.
      ({ProviderContainer container, Future<void> Function() pump}) fresh() {
        final journal = MemoryCommandJournalStorage();
        final onDevice = MemoryCommandJournalStorage();
        final container = createCatchAppContainer(
          overrides: [
            initialAppLocationProvider.overrideWithValue(target),
            firebaseFirestoreProvider.overrideWithValue(firestore),
            firebaseFunctionsProvider.overrideWithValue(backend.functions),
            firebaseStorageProvider.overrideWithValue(_NoFiles()),
            firebaseAuthProvider.overrideWithValue(
              MockFirebaseAuth(
                signedIn: true,
                mockUser: MockUser(
                  uid: backend.uid,
                  phoneNumber: backend.phone,
                ),
              ),
            ),
            forceUpdateRequiredProvider.overrideWithValue(
              const AsyncData(false),
            ),
            profileLocationInitializerProvider.overrideWith(_NoLocation.new),
            deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
            appAnalyticsProvider.overrideWithValue(
              AppAnalytics(
                reporter: const NoopAnalyticsReporter(),
                shouldCollect: false,
              ),
            ),
            errorLoggerProvider.overrideWithValue(
              ErrorLogger(
                shouldReportErrors: false,
                consoleSink: sweep.logged.add,
              ),
            ),
            appConnectivityProvider.overrideWith(
              (ref) => Stream.value(const [ConnectivityResult.wifi]),
            ),
            fcmServiceProvider.overrideWithValue(UnsupportedTestFcmService()),
            // The phone does these; here each one works.
            externalShareLauncherProvider.overrideWithValue((_) async {}),
            externalUrlLauncherProvider.overrideWithValue(
              (_, {mode = LaunchMode.platformDefault}) async => true,
            ),
            commandJournalStorageProvider.overrideWithValue(
              () async => journal,
            ),
            onDeviceStorageProvider.overrideWithValue(() async => onDevice),
          ],
        );
        return (
          container: container,
          pump: () => tester.pumpWidget(
            UncontrolledProviderScope(
              key: UniqueKey(),
              container: container,
              child: AppRouterRoot(routerProvider: router),
            ),
          ),
        );
      }

      Future<void> leave(ProviderContainer container) async {
        // Some screens write as they close, such as a chat marked as read.
        await sweep.close();
        container.dispose();
        await tester.runAsync(backend.undo);
        await pumpFeatureUiFor(tester, const Duration(minutes: 5));
      }

      final app = fresh();
      await sweep.open(app.pump);
      // Another company's service, which no test may reach.
      final outside = {
        for (final request in backend.requests)
          if (request.kind == 'outside') request.name,
      };
      if (!elsewhere.contains(route) && outside.isEmpty) {
        app.container
            .read(unexplainedFailuresProvider)
            .forEach((error) => sweep.note('did not load: $error'));
      }
      final asked = [for (final request in backend.requests) request.name];
      final usual = sweep.texts;
      final opened = [...sweep.logged];
      await leave(app.container);
      final appears = <String, List<String>>{};
      if (does.contains('fail')) {
        for (final name in asked.toSet().difference(outside)) {
          // An old address opens the same screen as the new one.
          if (!failed.add('$name on ${usual.join('|')}')) continue;
          final again = fresh();
          await sweep.openFailing(name, usual, again.pump);
          appears[name] = sweep.texts.difference(usual).toList();
          await leave(again.container);
        }
      }
      if (does.contains('press') && unique.add(usual.join('|'))) {
        ProviderContainer? now;
        await sweep.pressEach(
          reopen: () async {
            if (now case final before?) await leave(before);
            final again = fresh();
            now = again.container;
            await sweep.open(again.pump);
          },
          address: () =>
              '${now!.read(router).routerDelegate.currentConfiguration.lastOrNull?.matchedLocation}',
          known: known,
        );
        if (now case final last?) await leave(last);
      }
      final report = {
        'route': address,
        'asked': asked,
        'text': usual.toList(),
        'appears': appears,
        'pressed': sweep.presses,
        if (Platform.environment['CATCH_SCREENS_LOG'] != null) 'log': opened,
        'problems': [
          for (final (:doing, :what) in sweep.problems)
            {'doing': doing, 'what': what},
        ],
      };

      if (out == null) return expect(report['problems'], isEmpty);
      File(
        out,
      ).writeAsStringSync('${jsonEncode(report)}\n', mode: FileMode.append);
    }, skip: skip);
  }
}

final _routeView = RegExp(r'const (\w+) = RouteView<');
final _byName = RegExp(
  r"switch \([\w.]*queryParameters\['(\w+)'\]\) \{(.*?)\n *_ =>",
  dotAll: true,
);
final _name = RegExp(r"'([\w-]+)'(?=\s*(?:\|\||=>))");

/// The endings [app] tells screens apart by that a sweep does not open: a
/// `RouteView` its [sweep] file never names, or a name matched in a switch on
/// the address that is in none of its [views].
List<String> unsweptViews({
  required String app,
  required String sweep,
  required Map<String, List<String>> views,
}) {
  final swept = repoFile(sweep).readAsStringSync();
  final all = views.values.expand((endings) => endings).toSet();
  return [
    for (final file in Directory(repoFile(app).path).listSync(recursive: true))
      if (file is File &&
          file.path.endsWith('.dart') &&
          !file.path.endsWith('.g.dart'))
        for (final source in [file.readAsStringSync()]) ...[
          for (final match in _routeView.allMatches(source))
            if (!swept.contains(match[1]!)) match[1]!,
          for (final match in _byName.allMatches(source))
            for (final name in _name.allMatches(match[2]!))
              if (!all.any((it) => it.contains('${match[1]}=${name[1]}')))
                '${match[1]}=${name[1]}',
        ],
  ];
}

class _NoLocation extends ProfileLocationInitializer {
  @override
  Future<void> build() async {}
}

class _NoDeviceLocation extends DeviceLocation {
  @override
  Future<LocationCoordinate?> build() async => null;
}

/// Drawn overlays are the phone's; the plain channel has no such call.
class _QuietMaps extends MethodChannelGoogleMapsFlutter {
  @override
  Future<void> updateGroundOverlays(
    GroundOverlayUpdates groundOverlayUpdates, {
    required int mapId,
  }) async {}
}

class _QuietSound extends AudioplayersPlatformInterface {
  @override
  Stream<AudioEvent> getEventStream(String playerId) => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => _nothing(invocation);
}

class _QuietSounds extends GlobalAudioplayersPlatformInterface {
  @override
  Stream<GlobalAudioEvent> getGlobalEventStream() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => _nothing(invocation);
}

Object _nothing(Invocation invocation) => switch (invocation.memberName) {
  #getDuration || #getCurrentPosition => Future<int?>.value(),
  _ => Future<void>.value(),
};

/// A phone whose owner has not let the app see photos or files. The screen
/// that asked must say so.
class _NoPhotos extends Fake
    with MockPlatformInterfaceMixin
    implements ImagePickerPlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw _notAllowed;
}

class _NoFilePicking extends Fake
    with MockPlatformInterfaceMixin
    implements FilePickerPlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw _notAllowed;
}

final _notAllowed = PlatformException(
  code: 'photo_access_denied',
  message: 'The user did not allow photo access.',
);

/// File storage with nothing in it.
class _NoFiles extends Fake implements FirebaseStorage {
  @override
  Reference ref([String? path]) => _NoFile(path ?? '');
}

class _NoFile extends Fake implements Reference {
  _NoFile(this.fullPath);

  @override
  final String fullPath;

  @override
  Reference child(String path) => _NoFile('$fullPath/$path');

  @override
  Future<String> getDownloadURL() async => throw FirebaseException(
    plugin: 'firebase_storage',
    code: 'object-not-found',
  );
}
