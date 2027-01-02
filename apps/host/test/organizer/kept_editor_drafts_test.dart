import 'package:catch_events/data/organizer_moments_repository.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_host_app/events/moments/organizer_moments_screen.dart';
import 'package:catch_host_app/organizer/memberships/host_membership_plan_screen.dart';
import 'package:catch_host_app/organizer/profile_edit_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/data/host_membership_admin_repository.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kept_drafts.dart';

const _back = 'Your changes from last time are back. They aren’t saved yet.';

/// The editors with one Save keep what was changed until it is saved.
void main() {
  late MemoryCommandJournalStorage phone;
  setUp(() => phone = MemoryCommandJournalStorage());

  testWidgets('a membership plan comes back, and goes once it is saved', (
    tester,
  ) async {
    final plans = _Plans();
    Future<void> open() => _open(
      tester,
      phone,
      const HostMembershipPlanScreen(
        organizerId: 'org_fictional_trail_club',
        currencyCode: 'INR',
      ),
      plans: plans,
    );
    await open();
    expect(find.text(_back), findsNothing);
    await tester.enterText(_input('host-membership-plan-name'), 'Regulars');
    await tester.enterText(_input('host-membership-plan-monthly'), '900');
    await tester.tap(find.text('Early access to bookings'));
    // A trial is 30 days at most, so this one is not put back.
    await tester.enterText(_input('host-membership-plan-trial'), '45');
    await _close(tester);

    await open();
    expect(find.text(_back), findsOneWidget);
    expect(find.text('Regulars'), findsOneWidget);
    await tester.tap(find.text('Save plan'));
    await pumpFeatureUi(tester);
    expect(plans.saved.single.monthlyPriceInPaise, 90000);
    expect(plans.saved.single.trialDays, 0);
    expect(
      plans.saved.single.benefits,
      contains(isA<HostMembershipEarlyAccess>()),
    );
    await _close(tester);

    await open();
    expect(find.text(_back), findsNothing);
    expect(find.text('Regulars'), findsNothing);
    await _close(tester);
  });

  testWidgets('a name put back as it was leaves nothing to keep', (
    tester,
  ) async {
    Future<void> open() =>
        _open(tester, phone, const HostProfileEditScreen(hostProfile: null));
    await open();
    final name = _field('Your name', find.byType(TextField));
    await tester.enterText(name, 'Mira Kulkarni');
    await _close(tester);
    await open();
    expect(find.text('Mira Kulkarni'), findsOneWidget);
    await tester.enterText(name, '');
    await _close(tester);
    await open();
    expect(find.text(_back), findsNothing);
    await _close(tester);
  });

  testWidgets('an automatic message comes back with its choices, over what '
      'was saved since', (tester) async {
    Future<void> open(String title) => _open(
      tester,
      phone,
      OrganizerMomentEditScreen(
        scope: const OrganizerMomentScope.event('event-1'),
        initialMoment: _moment(title),
        onSaved: () {},
        onCancel: () {},
      ),
      moments: _Moments(),
    );
    await open('Doors open');
    await tester.enterText(_input('moment-name'), 'Tell the whole door');
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('moment-audience-duty')),
        matching: find.byType(CatchPickerField),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(
      find.descendant(
        of: find.byWidgetPredicate((widget) => widget is CatchMenuRow),
        matching: find.text('Event lead'),
      ),
    );
    await pumpFeatureUi(tester);
    await _close(tester);

    // A teammate has changed the title meanwhile, which nobody changed here.
    await open('Doors open at eight');
    expect(find.text('Tell the whole door'), findsOneWidget);
    expect(find.text('Event lead'), findsOneWidget);
    expect(find.text('Doors open at eight'), findsOneWidget);
    await _close(tester);
  });
}

Finder _field(String title, Finder matching) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is CatchFieldInput && widget.label == title,
  ),
  matching: matching,
);

Finder _input(String key) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.byType(TextField),
);

Future<void> _open(
  WidgetTester tester,
  MemoryCommandJournalStorage phone,
  Widget page, {
  _Plans? plans,
  _Moments? moments,
}) async {
  tester.view.physicalSize = const Size(520, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...keptDraftOverrides(phone),
        if (plans != null)
          hostMembershipAdminRepositoryProvider.overrideWithValue(plans),
        if (moments != null)
          organizerMomentsRepositoryProvider.overrideWithValue(moments),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            CatchNoticeOverlay(child: child ?? const SizedBox.shrink()),
        home: const Text('BEFORE'),
        routes: {'/page': (_) => page},
        initialRoute: '/page',
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await pumpFeatureUi(tester);
}

OrganizerMoment _moment(String title) => OrganizerMoment.fromCallableData({
  'momentId': 'moment-1',
  'scope': const OrganizerMomentScope.event('event-1').toJson(),
  'name': 'Tell the door',
  'initiation': const {'kind': 'manual'},
  'sense': 'audience',
  'audience': const {'kind': 'staffDuty', 'duty': 'functionCheckIn'},
  'action': {
    'kind': 'staffAttention',
    'duty': 'functionCheckIn',
    'severity': 'info',
    'titleTemplate': title,
  },
  'status': 'draft',
  'origin': 'organizer',
  'revision': 1,
});

class _Moments extends Fake implements OrganizerMomentsRepository {
  @override
  Stream<List<OrganizerMoment>> watchMoments(OrganizerMomentScope scope) =>
      Stream.value(const []);
}

class _Plans extends Fake implements HostMembershipAdminRepository {
  final saved = <HostMembershipPlanDraft>[];

  @override
  Future<HostMembershipProgramView> program({
    required String organizerId,
    HostMembershipProgramCommand command = HostMembershipProgramCommand.get,
  }) async => const HostMembershipProgramView(
    enabled: true,
    testMode: false,
    billingPause: HostMembershipBillingPauseState.active,
    memberCount: 0,
    routeAccountReady: true,
    feeConfigured: true,
    exists: true,
  );

  @override
  Future<List<HostMembershipPlan>> listPlans(String organizerId) async =>
      const [];

  @override
  Future<List<HostMembershipPlan>> savePlan({
    required String organizerId,
    required HostMembershipPlanDraft draft,
    String? planId,
    int? expectedRevision,
  }) async {
    saved.add(draft);
    return const [];
  }
}
