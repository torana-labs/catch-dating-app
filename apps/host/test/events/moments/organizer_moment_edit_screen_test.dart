import 'dart:async';

import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_events/data/organizer_moments_repository.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_host_app/events/moments/moment_choices.dart';
import 'package:catch_host_app/events/moments/organizer_moments_controller.dart';
import 'package:catch_host_app/events/moments/organizer_moments_screen.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_fixtures.dart';

const _event = OrganizerMomentScope.event('event-1');
const _program = OrganizerMomentScope.program('program-1');

class _Moments extends Fake implements OrganizerMomentsRepository {
  final saved = <(OrganizerMomentAudience, OrganizerMomentAction)>[];
  final begins = <OrganizerMomentInitiation>[];
  final ids = <String?>[];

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
    begins.add(initiation);
    ids.add(momentId);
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

const _messaging = HostMessagingSetup(
  organizerId: 'organizer-1',
  providerConfigured: true,
  embeddedSignup: HostWhatsappEmbeddedSignupConfig(
    appId: null,
    configId: null,
    graphVersion: null,
  ),
  connection: HostWhatsappConnection(
    connectionId: 'number-1',
    status: 'active',
    displayPhoneNumber: '+91 98765 00000',
    verifiedName: null,
    qualityRating: null,
    messagingLimitTier: null,
    templateSyncStatus: 'synced',
    webhookStatus: 'verified',
    testStatus: 'passed',
    revision: 1,
  ),
  templates: [],
);

/// A WhatsApp message to the guests of one function, timed by another.
final _guestMessage = OrganizerMoment.fromCallableData({
  'momentId': 'moment-2',
  'scope': _program.toJson(),
  'name': 'Cars soon',
  'initiation': const {
    'kind': 'anchored',
    'anchorKind': 'functionStart',
    'anchorId': 'gone',
    'offsetMinutes': -30,
  },
  'sense': 'audience',
  'audience': const {
    'kind': 'functionGuests',
    'functionId': 'sangeet',
    'rsvp': ['attending'],
  },
  'action': const {
    'kind': 'sendTemplate',
    'connectionId': 'number-1',
    'templateId': 'program_get_ready',
    'variables': <String, String>{},
  },
  'status': 'draft',
  'origin': 'organizer',
  'revision': 1,
});

/// A push timed by one guest's journey, which only the server sets up.
final _journeyPush = OrganizerMoment.fromCallableData({
  'momentId': 'moment-3',
  'scope': _program.toJson(),
  'name': 'On your way',
  'initiation': const {
    'kind': 'anchored',
    'anchorKind': 'travelLegTime',
    'anchorId': 'leg-1',
    'offsetMinutes': 0,
  },
  'sense': 'audience',
  'audience': const {'kind': 'households'},
  'action': const {
    'kind': 'push',
    'notificationType': 'eventReminder',
    'preferenceKey': 'matches',
  },
  'status': 'draft',
  'origin': 'organizer',
  'revision': 1,
});

Future<_Moments> _pump(
  WidgetTester tester,
  OrganizerMoment moment, {
  bool isNew = false,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final moments = _Moments();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        organizerMomentsRepositoryProvider.overrideWithValue(moments),
        organizerProgramDetailProvider(
          'program-1',
        ).overrideWith((ref) async => plannerDetail),
        hostMessagingSetupProvider(
          plannerDetail.program.organizerId,
        ).overrideWith((ref) async => _messaging),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OrganizerMomentEditScreen(
          scope: moment.scope,
          initialMoment: isNew ? null : moment,
          onSaved: () {},
          onCancel: () {},
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return moments;
}

Future<void> _choose(WidgetTester tester, String field, String name) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(ValueKey<String>(field)),
      matching: find.byType(CatchPickerField),
    ),
  );
  await pumpFeatureUi(tester);
  await tester.tap(
    find.descendant(
      of: find.byWidgetPredicate((widget) => widget is CatchMenuRow),
      matching: find.text(name),
    ),
  );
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

    await _choose(tester, 'moment-audience-duty', 'Door');
    await _save(tester);
    expect(moments.saved, isEmpty, reason: 'the attention item has no duty');

    await _choose(tester, 'moment-action-duty', 'Event lead');
    await _save(tester);
    final (audience, action) = moments.saved.single;
    expect(audience.duty, 'functionCheckIn');
    expect(audience.scopeIds, isEmpty);
    expect(action.duty, 'eventLead');
  });

  testWidgets('a new message saved again after a lost answer is the same one', (
    tester,
  ) async {
    final moments = await _pump(tester, _moment(_event), isNew: true);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('moment-name')),
        matching: find.byType(EditableText),
      ),
      'Bring a jacket',
    );
    await _choose(tester, 'moment-notification-type', 'Event reminder');
    final lost = Completer<void>();
    moments.held = lost.future;
    await tester.tap(find.byKey(const ValueKey('moment-save')));
    await tester.pump();
    lost.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    moments.held = null;
    await _save(tester);
    expect(moments.ids, hasLength(2));
    expect(moments.ids.first, isNotEmpty);
    expect(moments.ids.toSet(), hasLength(1));
  });

  testWidgets('a program message keeps its duty and places', (tester) async {
    final moments = await _pump(
      tester,
      _moment(_program, duty: 'hotelDesk', scopeIds: ['haveli']),
    );
    expect(find.text('Hotel desk'), findsNWidgets(2));
    expect(find.text('Lakeview Haveli'), findsOneWidget);
    await _save(tester);
    final (audience, action) = moments.saved.single;
    expect(audience.duty, 'hotelDesk');
    expect(audience.scopeIds, ['haveli']);
    expect(action.duty, 'hotelDesk');
  });

  testWidgets('a program message names its function, number and message, and '
      'picks each from a list', (tester) async {
    final moments = await _pump(tester, _guestMessage);
    expect(find.text('Sangeet'), findsOneWidget);
    expect(find.text('+91 98765 00000'), findsOneWidget);
    expect(find.text('Get ready'), findsOneWidget);
    expect(
      find.text('No longer available'),
      findsOneWidget,
      reason: 'the function it was timed by is gone',
    );

    await _choose(tester, 'moment-anchor-function', 'Wedding');
    await _choose(tester, 'moment-template', 'Your car is ready');
    await _choose(tester, 'moment-offset', '1 day before');
    await tester.tap(find.text('Maybe'));
    await _save(tester);
    expect(moments.begins.single.anchorId, 'wedding');
    expect(moments.begins.single.offsetMinutes, -1440);
    final (audience, action) = moments.saved.single;
    expect(audience.functionId, 'sangeet');
    expect(audience.rsvp, OrganizerMomentRsvpState.values);
    expect(action.connectionId, 'number-1');
    expect(action.templateId, ProgramMessageTemplate.transportReady.key);
  });

  testWidgets('an event message is offered only what an event can do', (
    tester,
  ) async {
    await _pump(tester, _moment(_event, duty: 'eventLead'));
    await tester.tap(find.text('Staff alert'));
    await pumpFeatureUi(tester);
    expect(find.text('Push notification'), findsOneWidget);
    expect(find.text('Message template'), findsNothing);
  });

  testWidgets('a push names its kind, follows that kind’s setting, and keeps '
      'a guest’s journey it was timed by', (tester) async {
    final moments = await _pump(tester, _journeyPush);
    expect(find.text('Event reminder'), findsOneWidget);
    expect(find.textContaining('leg-1'), findsNothing);
    expect(
      find.text('Guests who turned off “Event reminders” don’t get it.'),
      findsOneWidget,
    );
    await _save(tester);
    expect(moments.begins.single.anchorId, 'leg-1');
    expect(moments.saved.single.$2.preferenceKey, 'matches');

    await _choose(tester, 'moment-notification-type', 'Organizer announcement');
    await _save(tester);
    final action = moments.saved.last.$2;
    expect(action.notificationType, 'organizerUpdate');
    expect(action.preferenceKey, 'organizerUpdates');
  });

  testWidgets('what a message is timed from reads as a person would say it', (
    tester,
  ) async {
    await _pump(tester, _moment(_program, duty: 'hotelDesk'));
    await _choose(tester, 'moment-initiation', 'Around something');
    await _choose(tester, 'moment-anchor', 'The start of the program');
    await _choose(tester, 'moment-anchor', 'The last day to reply');
    await _choose(tester, 'moment-initiation', 'When something happens');
    await _choose(
      tester,
      'moment-trigger',
      'A guest’s flight is canceled or diverted',
    );
    expect(tester.takeException(), isNull);
  });

  Future<List<String>> offered(WidgetTester tester, Finder field) async {
    await tester.tap(field);
    await pumpFeatureUi(tester);
    final names = [
      for (final row
          in find
              .byWidgetPredicate((widget) => widget is CatchMenuRow)
              .evaluate())
        tester
            .widgetList<Text>(
              find.descendant(
                of: find.byElementPredicate((element) => element == row),
                matching: find.byType(Text),
              ),
            )
            .map((text) => text.data)
            .nonNulls
            .join(),
    ];
    await tester.tapAt(Offset.zero);
    await pumpFeatureUi(tester);
    return names;
  }

  testWidgets('a message offers only what the server takes together', (
    tester,
  ) async {
    await _pump(tester, _moment(_event, duty: 'eventLead'));
    final starts = await offered(
      tester,
      find.byKey(const ValueKey('moment-initiation')),
    );
    expect(starts, isNotEmpty);
    expect(
      starts,
      isNot(contains('When something happens')),
      reason: 'only a program has journeys that set a message off',
    );
    expect(find.text('Variables'), findsNothing);
  });

  testWidgets('a change that rules out another choice moves it along', (
    tester,
  ) async {
    final moments = await _pump(tester, _guestMessage);
    await _choose(tester, 'moment-initiation', 'When something happens');
    await _choose(tester, 'moment-audience', 'The person it’s about');
    expect(find.text('One person'), findsOneWidget);
    // Nobody is "the person it's about" once the host sends it by hand, and
    // staff have no phone number to send WhatsApp to.
    await _choose(tester, 'moment-initiation', 'By hand');
    expect(find.text('The person it’s about'), findsNothing);
    expect(find.text('A group'), findsOneWidget);
    await _choose(tester, 'moment-audience', 'Staff');
    expect(find.text('Message template'), findsNothing);
    await _choose(tester, 'moment-audience-duty', 'Hotel desk');
    await _choose(tester, 'moment-notification-type', 'Event reminder');
    await _save(tester);
    expect(moments.begins.single.kind, OrganizerMomentInitiationKind.manual);
    final (audience, action) = moments.saved.single;
    expect(audience.kind, OrganizerMomentAudienceKind.staffDuty);
    expect(action.kind, OrganizerMomentActionKind.push);
  });

  testWidgets('a feedback request saved again still goes to who came', (
    tester,
  ) async {
    final moments = await _pump(
      tester,
      OrganizerMoment.fromCallableData({
        'momentId': 'moment-4',
        'scope': _event.toJson(),
        'name': 'How was it?',
        'initiation': const {
          'kind': 'anchored',
          'anchorKind': 'scopeEnd',
          'offsetMinutes': 120,
        },
        'sense': 'audience',
        'audience': const {
          'kind': 'eventParticipants',
          'statuses': ['attended'],
        },
        'action': const {
          'kind': 'push',
          'notificationType': 'eventReminder',
          'preferenceKey': 'matches',
        },
        'status': 'draft',
        'origin': 'systemDefault',
        'revision': 1,
      }),
    );
    await _save(tester);
    expect(moments.saved.last.$1.statuses, ['attended']);
    await _choose(tester, 'moment-guests', 'Everyone who signed up');
    await _save(tester);
    expect(moments.saved.last.$1.statuses, ['signedUp', 'attended']);
    final wholeList = find.textContaining('this is everyone who signed up');
    expect(wholeList, findsNothing);
    await _choose(tester, 'moment-guests', 'Only people not checked in');
    expect(wholeList, findsOneWidget);
    await _save(tester);
    expect(moments.saved.last.$1.statuses, ['signedUp']);
  });

  test('an action is offered only to people it can reach', () {
    for (final audience in OrganizerMomentAudienceKind.values) {
      final offered = momentActions(audience);
      expect(offered, isNotEmpty);
      expect(
        offered.contains(OrganizerMomentActionKind.staffAttention),
        audience == OrganizerMomentAudienceKind.staffDuty,
      );
      expect(
        momentActions(audience, kept: OrganizerMomentActionKind.push),
        contains(OrganizerMomentActionKind.push),
        reason: 'a saved message keeps what it does',
      );
    }
  });
}
