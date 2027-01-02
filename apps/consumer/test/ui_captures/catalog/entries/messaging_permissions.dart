// Review captures for WhatsApp permissions: loading, not loaded, every kind of
// sender, one being stopped and one that could not be. Synthetic names only.

import 'dart:async';

import 'package:catch_consumer_app/settings/messaging_permissions_controller.dart';
import 'package:catch_consumer_app/settings/messaging_permissions_screen.dart';
import 'package:catch_safety/domain/messaging_permission.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

final messagingPermissionsCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'messaging_permissions',
    routeIds: const <String>['messagingPermissionsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(() async => _state()),
    builder: (context) => const MessagingPermissionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'messaging_permissions_loading',
    routeIds: const <String>['messagingPermissionsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      () => Completer<MessagingPermissionsState>().future,
    ),
    builder: (context) => const MessagingPermissionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'messaging_permissions_error',
    routeIds: const <String>['messagingPermissionsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      () async => throw StateError('permissions failed'),
    ),
    builder: (context) => const MessagingPermissionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'messaging_permissions_stop_pending',
    routeIds: const <String>['messagingPermissionsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      () async => _state(pendingKey: 'organizer:lantern:marketing'),
    ),
    builder: (context) => const MessagingPermissionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'messaging_permissions_stop_error',
    routeIds: const <String>['messagingPermissionsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      () async => _state(
        error: StateError('stop failed'),
        failedKey: 'organizer:lantern',
      ),
    ),
    builder: (context) => const MessagingPermissionsScreen(),
  ),
];

List<Object> _overrides(Future<MessagingPermissionsState> Function() read) =>
    <Object>[
      messagingPermissionsControllerProvider.overrideWith(
        () => _CapturePermissions(read),
      ),
    ];

class _CapturePermissions extends MessagingPermissionsController {
  _CapturePermissions(this._read);

  final Future<MessagingPermissionsState> Function() _read;

  @override
  Future<MessagingPermissionsState> build() => _read();
}

MessagingPermissionsState _state({
  String? pendingKey,
  Object? error,
  String? failedKey,
}) => MessagingPermissionsState(
  uid: 'guest',
  pendingKeys: {?pendingKey},
  error: error,
  failedKey: failedKey,
  page: MessagingPermissionPage(
    catchPermission: const MessagingPermission(
      organizerId: null,
      organizerName: null,
      status: MessagingPermissionStatus.optedIn,
      receiptId: 'app-grant',
    ),
    organizers: const [
      MessagingPermission(
        organizerId: 'lantern',
        organizerName: 'Lantern Lane Social',
        status: MessagingPermissionStatus.optedIn,
        receiptId: 'lantern-grant',
        purposes: {
          MessagingPermissionPurpose.eventOperations: MessagingPurposeDecision(
            status: MessagingPermissionStatus.optedIn,
            receiptId: 'operations-grant',
          ),
          MessagingPermissionPurpose.marketing: MessagingPurposeDecision(
            status: MessagingPermissionStatus.optedIn,
            receiptId: 'marketing-grant',
          ),
        },
      ),
      MessagingPermission(
        organizerId: 'harbour',
        organizerName: 'Harbour Coffee Club',
        status: MessagingPermissionStatus.optedOut,
        receiptId: 'harbour-stop',
      ),
    ],
    nextCursor: 'more',
  ),
);
