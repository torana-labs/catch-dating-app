// The stay planner's pages: the plan, its room board, the setup with one of its
// sheets, who is in which group, and the states before and without a plan.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_screen.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_programmes/data/program_lodging_providers.dart';
import 'package:catch_programmes/data/program_read_snapshots.dart';
import 'package:catch_programmes/domain/program_lodging_review.dart';
import 'package:catch_test_support/programs/program_lodging_test_fixtures.dart';
import 'package:catch_test_support/programs/program_operations_fixture.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/misc.dart' show Override;

/// The planner's providers over one repository, set up by [given].
List<Override> _lodging([
  void Function(FakeLodgingRepository repository)? given,
]) {
  final repository = FakeLodgingRepository();
  given?.call(repository);
  return [
    hostProgramFormatProvider(
      'program',
    ).overrideWithValue(CatchFormat.nightsOut),
    uidProvider.overrideWithValue(const AsyncData('actor')),
    programReadSnapshotStoreProvider.overrideWithValue(emptyProgramSnapshots()),
    programLodgingRepositoryProvider.overrideWithValue(repository),
  ];
}

void _twoHotels(FakeLodgingRepository repository) => repository.current =
    ProgramLodgingReview.fromCallableData(lodgingTwoHotelReviewJson());

/// Taps each of [words] in turn.
Future<void> Function(WidgetTester tester) _press(List<String> words) =>
    (tester) async {
      for (final word in words) {
        final row = find.text(word);
        // On a wide window this part is open already, with its name over it.
        if (row.evaluate().length > 1) continue;
        await tester.ensureVisible(row);
        await tester.tap(row);
        await pumpFeatureUi(tester);
      }
    };

Widget _page(BuildContext context) =>
    const HostProgramLodgingScreen(programId: 'program');

const _setup = 'Change dates, sharing and rooms';

final hostLodgingPageCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_programme_lodging',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _lodging(_twoHotels),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_board',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _lodging(_twoHotels),
    drive: _press(const ['Who is in which room']),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_setup',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _lodging(),
    drive: _press(const [_setup]),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_room_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _lodging(),
    drive: _press(const [_setup, '101']),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_guest_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _lodging(),
    drive: _press(const [_setup, 'Add a guest']),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_groups',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _lodging(),
    drive: _press(const [
      'Check who is in which group',
      'Guest name',
      'Local guest',
    ]),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_empty',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _lodging((repository) => repository.hasSetup = false),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _lodging(
      (repository) => repository.previewFailure = TimeoutException('No answer'),
    ),
    builder: _page,
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _lodging(
      (repository) =>
          repository.pendingPreview = Completer<ProgramLodgingReview>().future,
    ),
    builder: _page,
  ),
];
