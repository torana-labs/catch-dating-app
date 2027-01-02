import 'dart:async';

import 'package:catch_consumer_app/settings/messaging_permissions_controller.dart';
import 'package:catch_consumer_app/settings/messaging_permissions_screen.dart';
import 'package:catch_safety/domain/messaging_permission.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

// Who may send the guest WhatsApp updates: the app itself, an organizer with both
// kinds on, and one that was stopped.
final messagingPermissionsCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'messaging_permissions',
    routeIds: const <String>['messagingPermissionsScreen'],
    device: CaptureDevice.genericPhone,
    providerOverrides: <Object>[
      messagingPermissionsControllerProvider.overrideWith(
        () => _Permissions(() async => _permissions),
      ),
    ],
    builder: (context) => const MessagingPermissionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'messaging_permissions_loading',
    routeIds: const <String>['messagingPermissionsScreen'],
    device: CaptureDevice.genericPhone,
    disableAnimations: true,
    providerOverrides: <Object>[
      messagingPermissionsControllerProvider.overrideWith(
        () => _Permissions(() => Completer<MessagingPermissionsState>().future),
      ),
    ],
    builder: (context) => const MessagingPermissionsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'messaging_permissions_error',
    routeIds: const <String>['messagingPermissionsScreen'],
    device: CaptureDevice.genericPhone,
    providerOverrides: <Object>[
      messagingPermissionsControllerProvider.overrideWith(
        () => _Permissions(() async => throw StateError('offline')),
      ),
    ],
    builder: (context) => const MessagingPermissionsScreen(),
  ),
];

class _Permissions extends MessagingPermissionsController {
  _Permissions(this.read);

  final Future<MessagingPermissionsState> Function() read;

  @override
  Future<MessagingPermissionsState> build() => read();
}

final _permissions = MessagingPermissionsState(
  uid: 'guest-1',
  page: MessagingPermissionPage(
    catchPermission: const MessagingPermission(
      organizerId: null,
      organizerName: null,
      status: MessagingPermissionStatus.optedIn,
      receiptId: 'grant-1',
    ),
    organizers: const [
      MessagingPermission(
        organizerId: 'sea-face-social',
        organizerName: 'Sea Face Social',
        status: MessagingPermissionStatus.optedIn,
        receiptId: 'grant-2',
        purposes: {
          MessagingPermissionPurpose.eventOperations: MessagingPurposeDecision(
            status: MessagingPermissionStatus.optedIn,
            receiptId: 'grant-3',
          ),
          MessagingPermissionPurpose.marketing: MessagingPurposeDecision(
            status: MessagingPermissionStatus.optedIn,
            receiptId: 'grant-4',
          ),
        },
      ),
      MessagingPermission(
        organizerId: 'long-table-supper',
        organizerName: 'Long Table Supper Club',
        status: MessagingPermissionStatus.optedOut,
        receiptId: 'stop-1',
      ),
    ],
    nextCursor: null,
  ),
);
