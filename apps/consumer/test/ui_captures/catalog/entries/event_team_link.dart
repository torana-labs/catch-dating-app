// Review captures for an invite link to a pair or team, until it opens the
// event: reading, not read, and an event that is gone.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/events/event_team_link_screen.dart';
import 'package:catch_consumer_app/events/event_team_link_view_model.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;

final eventTeamLinkCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'event_team_link_loading',
    routeIds: const <String>['eventTeamLinkScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _link(() => Completer<Event?>().future),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'event_team_link_error',
    routeIds: const <String>['eventTeamLinkScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _link(() async => throw StateError('event failed')),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'event_team_link_not_found',
    routeIds: const <String>['eventTeamLinkScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _link(() async => null),
    builder: _page,
  ),
];

Widget _page(BuildContext context) =>
    const EventTeamLinkScreen(eventId: 'event-1', entryId: 'entry-1');

List<Object> _link(Future<Event?> Function() event) => [
  uidProvider.overrideWithValue(const AsyncData<String?>(null)),
  eventTeamLinkProvider('event-1').overrideWith((ref) => event()),
];
