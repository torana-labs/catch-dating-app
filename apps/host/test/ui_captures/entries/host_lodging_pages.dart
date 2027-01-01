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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

ScreenCaptureEntry _page(
  String id, {
  void Function(FakeLodgingRepository repository)? given,
  List<String> press = const [],
}) {
  final repository = FakeLodgingRepository();
  given?.call(repository);
  return ScreenCaptureEntry(
    id: id,
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: [
      hostProgramFormatProvider(
        'program',
      ).overrideWithValue(CatchFormat.nightsOut),
      uidProvider.overrideWithValue(const AsyncData('actor')),
      programReadSnapshotStoreProvider.overrideWithValue(
        emptyProgramSnapshots(),
      ),
      programLodgingRepositoryProvider.overrideWithValue(repository),
    ],
    drive: press.isEmpty
        ? null
        : (tester) async {
            for (final words in press) {
              await tester.ensureVisible(find.text(words).first);
              await tester.tap(find.text(words).first);
              await pumpFeatureUi(tester);
            }
          },
    builder: (_) => const HostProgramLodgingScreen(programId: 'program'),
  );
}

const _setup = 'Change dates, sharing and rooms';

final hostLodgingPageCaptures = <ScreenCaptureEntry>[
  _page(
    'host_programme_lodging',
    given: (repository) => repository.current =
        ProgramLodgingReview.fromCallableData(lodgingTwoHotelReviewJson()),
  ),
  _page(
    'host_programme_lodging_board',
    given: (repository) => repository.current =
        ProgramLodgingReview.fromCallableData(lodgingTwoHotelReviewJson()),
    press: const ['Who is in which room'],
  ),
  _page('host_programme_lodging_setup', press: const [_setup]),
  _page('host_programme_lodging_room_sheet', press: const [_setup, '101']),
  _page(
    'host_programme_lodging_guest_sheet',
    press: const [_setup, 'Add a guest'],
  ),
  _page(
    'host_programme_lodging_groups',
    press: const ['Check who is in which group', 'Guest name', 'Local guest'],
  ),
  _page(
    'host_programme_lodging_empty',
    given: (repository) => repository.hasSetup = false,
  ),
  _page(
    'host_programme_lodging_error',
    given: (repository) =>
        repository.previewFailure = TimeoutException('No answer'),
  ),
  _page(
    'host_programme_lodging_loading',
    given: (repository) =>
        repository.pendingPreview = Completer<ProgramLodgingReview>().future,
  ),
];
