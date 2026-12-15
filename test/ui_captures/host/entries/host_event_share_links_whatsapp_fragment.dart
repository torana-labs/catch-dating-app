// Marketing capture `host_event_share_links_whatsapp_fragment`: one widget cut out of `host_event_share_links`, so its
// names and numbers are that screen's. One file per marketing capture keeps
// each capture's inputs to its own imports; see
// docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fragments.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_fragment.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host_event_share_links.dart';

final hostEventShareLinksWhatsappFragmentCapture = ScreenCaptureEntry(
  id: 'host_event_share_links_whatsapp_fragment',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: CaptureDevice.fragmentPhone,
  marketingFixtureKeys: const <String>[
    'hostOperations.event.shareLinks.whatsappLink',
  ],
  disableAnimations: hostEventShareLinksCapture.disableAnimations,
  providerOverrides: hostEventShareLinksCapture.providerOverrides,
  builder: hostEventShareLinksCapture.builder,
  fragment: CaptureFragment(
    find: () =>
        find.byKey(const ValueKey<String>('host-event-invite-link-whatsapp')),
    padding: fragmentRowPadding,
  ),
);
