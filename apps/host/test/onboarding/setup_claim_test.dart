import 'dart:async';

import 'package:catch_host_app/onboarding/onboarding_controller.dart';
import 'package:catch_host_app/onboarding/setup_claim_body.dart';
import 'package:catch_host_app/onboarding/setup_find_body.dart';
import 'package:catch_host_app/onboarding/setup_screen.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_claims_repository.dart';
import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/onboarding/onboarding_fixtures.dart';

const _page = ClaimableOrganizer(
  organizerId: 'org-lantern',
  sources: [ClaimableOrganizerSource.salesCrmVerified],
  prefill: ClaimableOrganizerPrefill(
    name: 'Lantern Lane Social',
    cityName: 'Mumbai',
    categoryLabel: 'Quiz nights',
  ),
  filled: [ClaimableOrganizerField.name, ClaimableOrganizerField.city],
  missing: [ClaimableOrganizerField.description],
);

ProviderContainer _container() {
  final container = ProviderContainer(
    overrides: [
      appClockProvider.overrideWithValue(AppClock.custom(() => onboardingNow)),
    ],
  );
  addTearDown(container.dispose);
  container.listen(hostSetupControllerProvider, (_, _) {});
  return container;
}

class _ClaimsRepository extends Fake implements OrganizerClaimsRepository {
  _ClaimsRepository(this.found);

  final Future<ClaimableOrganizers> found;
  final claims = <String>[];

  @override
  Future<ClaimableOrganizers> findClaimableOrganizers() => found;

  @override
  Future<String> requestClaim({
    required String organizerId,
    required String requesterName,
    required OrganizerClaimRole role,
  }) async {
    claims.add('$organizerId|$requesterName|${role.name}');
    return 'claim-req-1';
  }
}

Future<_ClaimsRepository> _pumpSetup(
  WidgetTester tester,
  ClaimableOrganizers found, {
  Future<ClaimableOrganizers>? search,
}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repository = _ClaimsRepository(search ?? Future.value(found));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appClockProvider.overrideWithValue(
          AppClock.custom(() => onboardingNow),
        ),
        organizerClaimsRepositoryProvider.overrideWithValue(repository),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HostSetupScreen(restoreSavedDraft: false),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return repository;
}

void main() {
  group('claim state', () {
    test('a claim needs a found page, a name and a role', () {
      final container = _container();
      final setup = container.read(hostSetupControllerProvider.notifier)
        ..chooseClaim(_page);
      expect(container.read(hostSetupControllerProvider).claim.canSend, false);

      setup
        ..setClaimantName('Riya Kapoor')
        ..setClaimRole(OrganizerClaimRole.founder);
      final claim = container.read(hostSetupControllerProvider).claim;
      expect(claim.canSend, isTrue);
      expect(claim.organizer?.organizerId, 'org-lantern');
      expect(claim.sent, isFalse);
    });

    test('back from the form keeps what was typed; sent freezes it', () {
      final container = _container();
      container.read(hostSetupControllerProvider.notifier)
        ..chooseClaim(_page)
        ..setClaimantName('Riya Kapoor')
        ..cancelClaim();
      var claim = container.read(hostSetupControllerProvider).claim;
      expect(claim.organizer, isNull);
      expect(claim.claimantName, 'Riya Kapoor');

      container.read(hostSetupControllerProvider.notifier)
        ..chooseClaim(_page)
        ..setClaimRole(OrganizerClaimRole.owner)
        ..claimSent('claim-req-1', _page)
        ..setClaimantName('Changed')
        ..cancelClaim();
      claim = container.read(hostSetupControllerProvider).claim;
      expect(claim.requestId, 'claim-req-1');
      expect(claim.claimantName, 'Riya Kapoor');
      expect(claim.sent, isTrue);
    });

    test('a page already waiting for review goes straight to sent', () {
      final container = _container();
      container
          .read(hostSetupControllerProvider.notifier)
          .chooseClaim(
            const ClaimableOrganizer(
              organizerId: 'org-lantern',
              prefill: ClaimableOrganizerPrefill(name: 'Lantern Lane Social'),
              claimPending: true,
            ),
          );
      expect(container.read(hostSetupControllerProvider).claim.sent, isTrue);
    });
  });

  group('bodies', () {
    testWidgets('found pages show why, and one opens its claim', (
      tester,
    ) async {
      final calls = <String>[];
      await pumpOnboardingBody(
        tester,
        HostSetupFindBody(
          state: onboardingState(withDetails: false),
          cities: const [],
          onNameChanged: (_) {},
          onCityChanged: (_) {},
          onAreaChanged: (_) {},
          candidates: const [_page],
          onClaim: (page) => calls.add('claim:${page.organizerId}'),
        ),
      );

      expect(
        find.byKey(const ValueKey<String>('host-setup-found-org-lantern')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Mumbai · Quiz nights · '
          '${Brand.name}’s team confirmed your number',
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('host-setup-found-org-lantern')),
      );
      expect(calls, ['claim:org-lantern']);
    });

    testWidgets('sent shows what the page has, what it needs, and the check', (
      tester,
    ) async {
      var verified = 0;
      await pumpOnboardingBody(
        tester,
        HostSetupClaimSentBody(organizer: _page, onVerify: () => verified++),
      );

      expect(find.text('Claim sent'), findsOneWidget);
      expect(find.text('Already on the page'), findsOneWidget);
      expect(find.text('You add once it is yours'), findsOneWidget);
      expect(find.text('Name · City'), findsOneWidget);
      expect(find.text('A line about your events'), findsOneWidget);
      await tester.tap(find.text('Verify on the website now'));
      expect(verified, 1);
    });
  });

  group('setup', () {
    testWidgets('with the read off, setup starts a page exactly as before', (
      tester,
    ) async {
      await _pumpSetup(tester, ClaimableOrganizers.none);

      expect(find.byKey(const ValueKey('host-setup-find')), findsOneWidget);
      expect(find.text('Start your page'), findsOneWidget);
      expect(find.text('Is this you?'), findsNothing);
    });

    testWidgets('a found page is claimed with a name and a role', (
      tester,
    ) async {
      final repository = await _pumpSetup(
        tester,
        const ClaimableOrganizers(enabled: true, candidates: [_page]),
      );

      expect(find.text('Is this you?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('host-setup-found-org-lantern')),
      );
      await pumpFeatureUi(tester);

      expect(find.text('Claim your page'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('host-setup-claim-name')),
          matching: find.byType(EditableText),
        ),
        'Riya Kapoor',
      );
      await ensureCentered(tester, find.text('Your role'));
      await tester.tap(
        find.byKey(const ValueKey<String>('host-setup-claim-role')),
      );
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Founder'));
      await pumpFeatureUi(tester);
      await tester.pump();
      await tester.tap(find.text('Send claim'));
      await pumpFeatureUi(tester);

      expect(repository.claims, ['org-lantern|Riya Kapoor|founder']);
      expect(
        find.byKey(const ValueKey('host-setup-claim-sent')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Lantern Lane Social is waiting for review. ${Brand.name}’s team checks '
          'claims and lets you know once the page is yours.',
        ),
        findsOneWidget,
      );
      expect(find.text('You add once it is yours'), findsOneWidget);
    });

    testWidgets('a page found while the host types moves nothing', (
      tester,
    ) async {
      final search = Completer<ClaimableOrganizers>();
      await _pumpSetup(tester, ClaimableOrganizers.none, search: search.future);
      final name = find.byKey(const ValueKey<String>('host-setup-name'));
      await tester.enterText(
        find.descendant(of: name, matching: find.byType(EditableText)),
        'Moonmoth',
      );
      final stood = tester.getRect(name);

      search.complete(
        const ClaimableOrganizers(enabled: true, candidates: [_page]),
      );
      await pumpFeatureUi(tester);

      expect(find.text('Is this you?'), findsOneWidget);
      expect(find.text('Moonmoth'), findsOneWidget);
      expect(tester.getRect(name), stood);
    });
  });
}
