import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/page_edit_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

void main() {
  testWidgets('photos the page refuses say so, and Retry sends them afresh', (
    tester,
  ) async {
    final media = _Media()..refuse = StateError('the save failed');
    await _pump(tester, media, lanternLane());
    await _tap(tester, 'page-edit-add-photo');
    // The files reached 100%; the page did not take them.
    expect(find.textContaining('Uploading…'), findsNothing);
    expect(find.text('Upload failed'), findsOneWidget);

    media.refuse = null;
    await _tap(tester, 'page-edit-retry-new');
    expect(find.text('Upload failed'), findsNothing);
    expect(media.sent, hasLength(2));
    final retried = media.sent.last.single as HostNewOrganizerPhotoInput;
    expect(retried.uploadedPhoto, isNull, reason: 'the first file was let go');
  });

  testWidgets('a refused logo says so by the logo, and a refused photo goes '
      'with its reason', (tester) async {
    final media = _Media()..refuse = StateError('the save failed');
    await _pump(tester, media, lanternLane());
    Finder failed(String part) => find.byWidgetPredicate(
      (widget) =>
          widget is CatchControlField &&
          widget.label == part &&
          widget.error != null,
    );
    await _tap(tester, 'page-edit-logo');
    expect(failed('Logo'), findsOneWidget);
    expect(failed('Photos'), findsNothing);

    await _tap(tester, 'page-edit-add-photo');
    expect(failed('Photos'), findsOneWidget);
    await _tap(tester, 'page-edit-drop-new');
    expect(failed('Photos'), findsNothing);
  });

  testWidgets('with no logo a tap on it picks one', (tester) async {
    final media = _Media();
    await _pump(tester, media, lanternLane());
    await _tap(tester, 'page-edit-logo');
    expect(media.logo, 'picked');
  });

  testWidgets('a logo that is there is changed or removed from its sheet', (
    tester,
  ) async {
    final media = _Media();
    await _pump(
      tester,
      media,
      lanternLane().copyWith(
        profileImageUrl: 'https://example.invalid/logo.jpg',
      ),
    );
    await _tap(tester, 'page-edit-logo');
    expect(media.logo, isNull);
    await _tap(tester, 'page-edit-logo-remove');
    expect(media.logo, 'removed');

    await _tap(tester, 'page-edit-logo');
    await _tap(tester, 'page-edit-logo-change');
    expect(media.logo, 'picked');
  });
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await pumpFeatureUi(tester);
}

Future<void> _pump(
  WidgetTester tester,
  _Media media,
  Organizer organizer,
) async {
  tester.view.physicalSize = const Size(390, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      hostOrganizerScopeProvider(organizerId: organizer.id).overrideWithValue((
        scope: HostOrganizerScope(
          uid: organizerOwnerUid,
          organizer: organizer,
          organizers: [organizer],
        ),
        gap: null,
        error: null,
      )),
      hostOrganizerEditControllerProvider.overrideWithValue(media),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: MaterialSdkBridge.builder(),
        home: OrganizerPageEditScreen(initialOrganizerId: organizer.id),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

/// Uploads every photo, then answers the save with [refuse] when it is set.
class _Media extends Fake implements HostOrganizerEditActions {
  @override
  Future<void> discardOrganizerMedia({
    List<HostOrganizerMediaInput> photoInputs = const [],
    HostPickedOrganizerLogo? logo,
  }) async {}

  Object? refuse;
  String? logo;
  final sent = <List<HostOrganizerMediaInput>>[];

  @override
  Future<List<HostPickedOrganizerPhoto>> pickOrganizerPhotos({
    int? limit,
  }) async => [
    HostPickedOrganizerPhoto(
      id: 'new',
      image: XFile.fromData(Uint8List(1), name: 'new.jpg'),
      bytes: Uint8List(1),
    ),
  ];

  @override
  Future<HostPickedOrganizerLogo?> pickOrganizerLogo() async =>
      HostPickedOrganizerLogo(
        id: 'logo',
        image: XFile.fromData(Uint8List(1), name: 'logo.jpg'),
        bytes: Uint8List(1),
      );

  @override
  Future<HostOrganizerMediaSaveResult> updateOrganizerMedia({
    required Organizer organizer,
    List<HostOrganizerMediaInput>? photoInputs,
    HostPickedOrganizerLogo? logo,
    bool removeLogo = false,
    ValueChanged<HostOrganizerMediaProgress>? onProgress,
  }) async {
    if (logo != null) this.logo = 'picked';
    if (removeLogo) this.logo = 'removed';
    if (photoInputs != null) {
      sent.add(photoInputs);
      onProgress?.call(
        const HostOrganizerMediaProgress(
          id: 'new',
          state: ImageUploadJobState(
            stage: ImageUploadJobStage.uploading,
            progress: 1,
          ),
        ),
      );
    }
    if (refuse case final error?) throw error;
    return HostOrganizerMediaSaveResult(
      photoInputs: photoInputs,
      logo: logo,
      failures: const {},
      attached: true,
    );
  }
}
