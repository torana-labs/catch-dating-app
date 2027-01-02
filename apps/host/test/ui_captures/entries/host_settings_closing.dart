// Review captures for closing an organizer and deleting an account from
// Settings: the questions before each, what an owner settles first, and a try
// that did not go through. Synthetic names and ids only.

import 'package:catch_kernel/brand.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/organizer/organizer_captures.dart';
import '../shared/host_routed_shell_capture.dart';

final _name = organizerCaptureOrganizer.name;

final hostSettingsClosingCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_organizer_settings_close',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    includeOverlays: true,
    providerOverrides: _overrides(),
    builder: (context) => organizerSettingsCapture(),
    drive: (tester) => _tap(tester, 'settings-row-close-organizer'),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_settings_close_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    includeOverlays: true,
    providerOverrides: _overrides(
      closeError: FirebaseFunctionsException(
        code: 'failed-precondition',
        message:
            'Cancel its 2 upcoming events first, then you can close $_name.',
      ),
    ),
    builder: (context) => organizerSettingsCapture(),
    drive: (tester) async {
      await _tap(tester, 'settings-row-close-organizer');
      await tester.tap(find.text('Close'));
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_settings_delete_closes',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    includeOverlays: true,
    providerOverrides: _overrides(
      preview: AccountDeletionPreview(closesOrganizers: [_name]),
    ),
    builder: (context) => organizerSettingsCapture(),
    drive: (tester) => _tap(tester, 'settings-row-delete'),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_settings_delete_refused',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    includeOverlays: true,
    providerOverrides: _overrides(
      preview: AccountDeletionPreview(
        refusal:
            'You own $_name, which has 2 upcoming events and 5 members still '
            'being charged. In ${Brand.storesHostAppName}, hand it to someone on your team '
            'or close it. Then you can delete your account.',
      ),
    ),
    builder: (context) => organizerSettingsCapture(),
    drive: (tester) => _tap(tester, 'settings-row-delete'),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_settings_delete_check_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    includeOverlays: true,
    providerOverrides: _overrides(
      previewError: FirebaseFunctionsException(
        code: 'unavailable',
        message: 'unavailable',
      ),
    ),
    builder: (context) => organizerSettingsCapture(),
    drive: (tester) => _tap(tester, 'settings-row-delete'),
  ),
];

List<Object> _overrides({
  AccountDeletionPreview? preview,
  Object? previewError,
  Object? closeError,
}) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [organizerCaptureOrganizer],
    ownedOrganizers: [organizerCaptureOrganizer],
  ),
  ...organizerCaptureOverrides(),
  safetyRepositoryProvider.overrideWithValue(_Safety(preview, previewError)),
  organizersRepositoryProvider.overrideWithValue(
    FakeOrganizersRepository()..closeOrganizerError = closeError,
  ),
];

Future<void> _tap(WidgetTester tester, String key) async {
  final row = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(row);
  await pumpFeatureUi(tester);
  await tester.tap(row);
  await pumpFeatureUi(tester);
}

class _Safety extends Fake implements SafetyRepository {
  _Safety(this._preview, this._error);

  final AccountDeletionPreview? _preview;
  final Object? _error;

  @override
  Future<AccountDeletionPreview?> previewAccountDeletion() async {
    if (_error case final error?) throw error;
    return _preview;
  }
}
