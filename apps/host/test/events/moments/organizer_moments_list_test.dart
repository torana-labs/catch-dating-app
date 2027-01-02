import 'dart:async';

import 'package:catch_events/data/organizer_moments_repository.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_host_app/events/moments/organizer_moments_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _scope = OrganizerMomentScope.event('event-1');

OrganizerMoment _moment(String id, String status) =>
    OrganizerMoment.fromCallableData({
      'momentId': id,
      'scope': _scope.toJson(),
      'name': 'Note $id',
      'initiation': const {'kind': 'manual'},
      'sense': 'audience',
      'audience': const {
        'kind': 'eventParticipants',
        'statuses': ['signedUp'],
      },
      'action': const {
        'kind': 'push',
        'notificationType': 'eventReminder',
        'preferenceKey': 'matches',
      },
      'status': status,
      'origin': 'organizer',
      'revision': 1,
    });

class _Moments extends Fake implements OrganizerMomentsRepository {
  final keys = <String>[];
  var answer = Completer<String>();

  @override
  Stream<List<OrganizerMoment>> watchMoments(OrganizerMomentScope scope) =>
      Stream.value([_moment('ready', 'armed'), _moment('over', 'done')]);

  @override
  Future<String> runMoment(
    OrganizerMomentScope scope,
    String momentId, {
    required String requestKey,
  }) {
    keys.add(requestKey);
    return answer.future;
  }
}

void main() {
  Future<_Moments> open(WidgetTester tester) async {
    final moments = _Moments();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          organizerMomentsRepositoryProvider.overrideWithValue(moments),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const OrganizerMomentsScreen(scope: _scope),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return moments;
  }

  Future<void> run(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('moment-ready')));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Run now'));
    await pumpFeatureUi(tester);
  }

  testWidgets('a message sent by hand goes once, also when it is tried again', (
    tester,
  ) async {
    final moments = await open(tester);
    // While it is on its way the row has a spinner, which never settles.
    Future<void> moment() async {
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    }

    await tester.tap(find.byKey(const ValueKey('moment-ready')));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Run now'));
    await moment();
    // Its row opens nothing.
    await tester.tap(find.byKey(const ValueKey('moment-ready')));
    await moment();
    expect(find.text('Run now'), findsNothing);

    moments.answer.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);

    moments.answer = Completer()..complete('run-1');
    await run(tester);
    expect(find.byType(CatchLocalizedErrorBanner), findsNothing);
    expect(moments.keys, hasLength(2));
    expect(
      moments.keys.toSet(),
      hasLength(1),
      reason: 'the server tells a repeat by its key',
    );

    await run(tester);
    expect(moments.keys.toSet(), hasLength(2), reason: 'a new send');
  });

  testWidgets('a message that is over opens no form', (tester) async {
    await open(tester);
    await tester.tap(find.text('Note over'));
    await pumpFeatureUi(tester);
    expect(find.text('Save moment'), findsNothing);
  });
}
