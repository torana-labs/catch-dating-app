import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_pages/live_room/event_success_room_map.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui_captures/host_capture_catalog.dart' show findScreenCapture;

/// The server's answers: every move raises the plan's revision by one.
class _Moves extends EventSuccessController {
  _Moves(this.expected);

  final List<int> expected;

  @override
  Future<EventSuccessSpatialActionResult> controlSpatialPlacement({
    required String eventId,
    required int expectedRevision,
    required EventSuccessSpatialAction action,
    required String moduleId,
    required String uid,
    String? destinationUnitId,
    EventSuccessSpatialScope? scope,
  }) async {
    expected.add(expectedRevision);
    return EventSuccessSpatialActionResult(
      revision: expectedRevision + 1,
      destinations: const [],
    );
  }
}

void main() {
  testWidgets(
    'a seated night opens the rebuilt console, whose Room shows the seat map',
    (tester) async {
      tester.view.physicalSize = const Size(430, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final expected = <int>[];
      final fixture = findScreenCapture('host_live_room_workspace');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...fixture.providerOverrides,
            eventSuccessControllerProvider.overrideWith(() => _Moves(expected)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: Builder(builder: fixture.builder)),
          ),
        ),
      );
      // A saved room layout opens the rebuilt console.
      await pumpUntilFound(tester, find.byType(HostLiveScreen));
      await pumpUntilFound(tester, find.text('Room'));
      await tester.tap(find.text('Room'));
      await pumpUntilFound(tester, find.byType(EventSuccessRoomMap));
      await tester.pump();
      final map = tester.widget<EventSuccessRoomMap>(
        find.byType(EventSuccessRoomMap),
      );
      expect(map.assignments, isNotEmpty);
      // A second move goes by the revision the first one answered with.
      for (var i = 0; i < 2; i++) {
        await map.onReassign!(
          map.assignments.first,
          map.layout.units.first.id,
          EventSuccessSpatialScope.pinned,
        );
      }
      expect(expected.last, expected.first + 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await fixture.cleanup?.call(tester);
    },
  );
}
