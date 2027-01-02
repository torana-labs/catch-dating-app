import 'dart:async';

import 'package:catch_host_app/events/access/host_event_staff_section.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Asha has access until it is revoked; [failing] fails the read.
class _Staff extends Fake implements HostEventStaffRepository {
  _Staff({this.failing = false, this.nobody = false, this.two = false});

  bool failing;
  final bool nobody;

  /// Dev has access as well.
  final bool two;

  /// Holds a change until the test lets it go.
  Completer<void>? gate;
  final revoked = <String>[];

  HostEventStaffList get _list => HostEventStaffList(
    eventId: 'event-1',
    members: [
      if (!nobody)
        HostEventStaffMember(
          uid: 'asha',
          displayName: 'Asha Menon',
          phoneLastFour: '4210',
          status: !revoked.contains('asha@3')
              ? HostEventStaffStatus.active
              : HostEventStaffStatus.revoked,
          expiresAt: DateTime(2030, 6, 21, 11),
          revision: 3,
        ),
      if (two)
        HostEventStaffMember(
          uid: 'dev',
          displayName: 'Dev Pillai',
          phoneLastFour: '7788',
          status: revoked.contains('dev@1')
              ? HostEventStaffStatus.revoked
              : HostEventStaffStatus.active,
          expiresAt: DateTime(2030, 6, 21, 11),
          revision: 1,
        ),
    ],
  );

  @override
  Future<HostEventStaffList> listStaff({
    required String organizerId,
    required String eventId,
  }) async => failing ? throw StateError('offline') : _list;

  @override
  Future<HostEventStaffList> revoke({
    required String eventId,
    required HostEventStaffMember member,
  }) async {
    revoked.add('${member.uid}@${member.revision}');
    await gate?.future;
    return _list;
  }
}

Future<void> _pump(
  WidgetTester tester,
  _Staff staff, {
  ClipboardSetter? clipboard,
}) async {
  await pumpEventsTestApp(
    tester,
    const Scaffold(
      body: SingleChildScrollView(
        child: HostEventStaffSection(
          organizerId: 'organizer-1',
          eventId: 'event-1',
        ),
      ),
    ),
    overrides: [
      hostEventStaffRepositoryProvider.overrideWithValue(staff),
      if (clipboard != null)
        clipboardSetterProvider.overrideWithValue(clipboard),
    ],
    signedInUid: 'host-1',
  );
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('who has the door shows at once, and is revoked after a yes', (
    tester,
  ) async {
    final staff = _Staff();
    await _pump(tester, staff);
    expect(find.text('Asha Menon'), findsOneWidget);
    expect(find.textContaining('Phone ending 4210'), findsOneWidget);
    expect(find.text('Add event staff'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await pumpFeatureUi(tester);
    expect(staff.revoked, isEmpty);
    expect(find.text('Remove Asha Menon’s door access?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.widgetWithText(CatchButton, 'Remove'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(staff.revoked, ['asha@3']);
    expect(find.text('Removed'), findsOneWidget);
    expect(find.text('Phone ending 4210'), findsOneWidget);
    expect(find.text('Remove'), findsNothing);
  });

  testWidgets('two people removed one after the other are both removed', (
    tester,
  ) async {
    final staff = _Staff(two: true)..gate = Completer<void>();
    await _pump(tester, staff);
    for (final uid in ['asha', 'dev']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey(uid)),
          matching: find.text('Remove'),
        ),
      );
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.widgetWithText(CatchButton, 'Remove'),
        ),
      );
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    }
    expect(staff.revoked, ['asha@3'], reason: 'the second waits its turn');
    staff.gate!.complete();
    await pumpFeatureUi(tester);
    expect(staff.revoked, ['asha@3', 'dev@1']);
    expect(find.text('Removed'), findsNWidgets(2));
  });

  testWidgets('a list that did not load says so once and offers another try', (
    tester,
  ) async {
    final staff = _Staff(failing: true);
    await _pump(tester, staff);
    expect(find.text('Try again'), findsOneWidget);
    staff.failing = false;
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('Asha Menon'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('a link that was not copied is said by the link, and stays', (
    tester,
  ) async {
    var broken = true;
    await _pump(
      tester,
      _Staff(),
      clipboard: (_) async => broken ? throw StateError('no clipboard') : null,
    );
    final copy = find.text('Copy staff link');
    final failure = find.byType(CatchLocalizedErrorBanner);
    await tester.tap(copy);
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
    expect(
      tester.getBottomLeft(failure).dy,
      lessThan(tester.getTopLeft(copy).dy),
    );
    broken = false;
    await tester.tap(copy);
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
    expect(failure, findsNothing);
  });

  testWidgets('with nobody yet it says how to add someone', (tester) async {
    await _pump(tester, _Staff(nobody: true));
    expect(find.textContaining('Add someone by the phone number'), findsOne);
    expect(find.text('Add event staff'), findsOneWidget);
  });
}
