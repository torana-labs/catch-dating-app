import 'dart:async';

import 'package:catch_events/data/organizer_moments_repository.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_host_app/events/moments/organizer_moments_controller.dart';
import 'package:catch_host_app/events/moments/organizer_moments_screen.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _event = OrganizerMomentScope.event('event-1');
const _program = OrganizerMomentScope.program('program-1');

class _Moments extends Fake implements OrganizerMomentsRepository {
  final saved = <(OrganizerMomentAudience, OrganizerMomentAction)>[];

  /// Holds each save until it completes.
  Future<void>? held;

  @override
  Stream<List<OrganizerMoment>> watchMoments(OrganizerMomentScope scope) =>
      Stream.value(const []);

  @override
  Future<OrganizerMoment> upsertMoment({
    required OrganizerMomentScope scope,
    String? momentId,
    required String name,
    required OrganizerMomentInitiation initiation,
    required OrganizerMomentSense sense,
    required OrganizerMomentAudience audience,
    required OrganizerMomentAction action,
  }) async {
    saved.add((audience, action));
    await held;
    return _moment(scope, duty: audience.duty, scopeIds: audience.scopeIds);
  }
}

OrganizerMoment _moment(
  OrganizerMomentScope scope, {
  String? duty,
  List<String> scopeIds = const [],
}) => OrganizerMoment.fromCallableData({
  'momentId': 'moment-1',
  'scope': scope.toJson(),
  'name': 'Tell the door',
  'initiation': const {'kind': 'manual'},
  'sense': 'audience',
  'audience': {'kind': 'staffDuty', 'duty': duty, 'scopeIds': scopeIds},
  'action': {
    'kind': 'staffAttention',
    'duty': duty,
    'severity': 'info',
    'titleTemplate': 'Doors open',
  },
  'status': 'draft',
  'origin': 'organizer',
  'revision': 1,
});

Future<_Moments> _pump(WidgetTester tester, OrganizerMoment moment) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
        home: OrganizerMomentEditScreen(
          scope: moment.scope,
          initialMoment: moment,
          onSaved: () {},
          onCancel: () {},
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return moments;
}

Future<void> _pick(WidgetTester tester, String field, String duty) async {
  await tester.tap(find.byKey(ValueKey<String>(field)));
  await pumpFeatureUi(tester);
  await tester.tap(find.widgetWithText(CatchMenuRow<Object?>, duty));
  await pumpFeatureUi(tester);
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('moment-save')));
  await pumpFeatureUi(tester);
}

void main() {
  test('a message saved after its list closed is still saved', () async {
    final answer = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        organizerMomentsRepositoryProvider.overrideWithValue(
          _Moments()..held = answer.future,
        ),
      ],
    );
    addTearDown(container.dispose);
    final list = organizerMomentsControllerProvider(_event);
    final open = container.listen(list, (_, _) {});
    await container.read(list.future);
    final moment = _moment(_event, duty: 'door');
    final saving = container
        .read(list.notifier)
        .save(
          name: moment.name,
          initiation: moment.initiation,
          sense: moment.sense,
          audience: moment.audience,
          action: moment.action,
        );
    open.close();
    await container.pump();
    answer.complete();
    expect((await saving).momentId, 'moment-1');
  });

  testWidgets('an event message picks from the jobs event staff hold', (
    tester,
  ) async {
    // "dispatch" was typed by hand and nobody holds it, so it reached nobody.
    final moments = await _pump(tester, _moment(_event, duty: 'dispatch'));
    expect(find.text('dispatch'), findsNothing);
    expect(
      find.byKey(const ValueKey('moment-audience-scopes')),
      findsNothing,
      reason: 'event staff are not held to places',
    );

    await _save(tester);
    expect(moments.saved, isEmpty);
    expect(find.text('Pick a job.'), findsOneWidget);

    await _pick(tester, 'moment-audience-duty', 'Door');
    await _save(tester);
    expect(moments.saved, isEmpty, reason: 'the attention item has no duty');

    await _pick(tester, 'moment-action-duty', 'Event lead');
    await _save(tester);
    final (audience, action) = moments.saved.single;
    expect(audience.duty, 'functionCheckIn');
    expect(audience.scopeIds, isEmpty);
    expect(action.duty, 'eventLead');
  });

  testWidgets('a program message keeps its duty and places', (tester) async {
    final moments = await _pump(
      tester,
      _moment(_program, duty: 'hotelDesk', scopeIds: ['hotel-1']),
    );
    expect(find.text('Hotel desk'), findsNWidgets(2));
    await _save(tester);
    final (audience, action) = moments.saved.single;
    expect(audience.duty, 'hotelDesk');
    expect(audience.scopeIds, ['hotel-1']);
    expect(action.duty, 'hotelDesk');
  });

  testWidgets('what a message is timed from reads as a person would say it', (
    tester,
  ) async {
    await _pump(tester, _moment(_program, duty: 'hotelDesk'));
    await _pick(tester, 'moment-initiation', 'Around something');
    await _pick(tester, 'moment-anchor', 'The start of the program');
    await _pick(tester, 'moment-anchor', 'The last day to reply');
    await _pick(tester, 'moment-initiation', 'When something happens');
    await _pick(
      tester,
      'moment-trigger',
      'A guest’s flight is canceled or diverted',
    );
    expect(tester.takeException(), isNull);
  });
}
