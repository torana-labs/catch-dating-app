import 'package:catch_host_app/onboarding/setup_details_body.dart';
import 'package:catch_host_app/onboarding/setup_done_body.dart';
import 'package:catch_host_app/onboarding/setup_find_body.dart';
import 'package:catch_host_app/onboarding/setup_payments_body.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/domain/organizer_signup_source.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/onboarding/onboarding_fixtures.dart';

void main() {
  testWidgets('Start your page asks for the name, the city and the area', (
    tester,
  ) async {
    final calls = <String>[];
    await pumpOnboardingBody(
      tester,
      HostSetupFindBody(
        state: onboardingState(withDetails: false),
        cities: hostCityOptions,
        onNameChanged: (value) => calls.add('name:$value'),
        onCityChanged: (value) => calls.add('city:$value'),
        onAreaChanged: (value) => calls.add('area:$value'),
      ),
    );

    expect(
      find.textContaining('This is where guests find you'),
      findsOneWidget,
    );
    expect(find.text('Where you run things'), findsOneWidget);
    expect(find.text('Lantern Lane Social'), findsWidgets);
    expect(find.text('Bandra West'), findsWidgets);
    expect(find.text('Claim this page'), findsNothing);

    expect(find.text('Not listed? Choose the nearest one.'), findsOneWidget);
    await tester.ensureVisible(find.byIcon(CatchIcons.expand));
    await tester.tap(find.byIcon(CatchIcons.expand));
    await pumpFeatureUi(tester);
    // The list is by name, so the first one is on screen.
    await tester.tap(find.text('Agartala').hitTestable());
    await pumpFeatureUi(tester);
    expect(calls, ['city:in-tr-agartala']);
  });

  testWidgets('Check your details shows the logo, the formats and the link', (
    tester,
  ) async {
    final formats = <Set<HostSetupFormat>>[];
    var logo = 0;
    await pumpOnboardingBody(
      tester,
      HostSetupDetailsBody(
        state: onboardingState(step: HostSetupStep.details),
        onPickLogo: () => logo++,
        onDescriptionChanged: (_) {},
        onFormatsChanged: formats.add,
        onSignupSourceChanged: (_) {},
        createError: 'Could not create the page.',
      ),
    );

    expect(find.text('What you run'), findsOneWidget);
    for (final label in [
      'Quizzes',
      'Social runs',
      'Suppers',
      'Racket sports',
      'Parties',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Your page'), findsOneWidget);
    expect(find.text('Your link is made when you finish'), findsOneWidget);
    expect(find.text('Could not create the page.'), findsOneWidget);

    expect(find.textContaining('Google and Meta'), findsNothing);

    await tester.tap(find.text('Social runs'));
    await tester.tap(find.byKey(const ValueKey('host-setup-logo')));
    expect(formats, [
      {HostSetupFormat.games, HostSetupFormat.dinner, HostSetupFormat.run},
    ]);
    expect(logo, 1);
  });

  testWidgets('how they heard is picked from a list, and can be taken out', (
    tester,
  ) async {
    final answers = <OrganizerSignupSource?>[];
    Future<void> pump(OrganizerSignupSource? picked) => pumpOnboardingBody(
      tester,
      HostSetupDetailsBody(
        state: onboardingState(
          step: HostSetupStep.details,
          signupSource: picked,
        ),
        onPickLogo: () {},
        onDescriptionChanged: (_) {},
        onFormatsChanged: (_) {},
        onSignupSourceChanged: answers.add,
      ),
    );
    final field = find.byKey(
      const ValueKey<String>('host-setup-signup-source'),
    );

    await pump(null);
    await ensureCentered(tester, field);
    await tester.tap(field);
    await pumpFeatureUi(tester);
    for (final label in [
      'Instagram or Facebook ad',
      'Google search',
      'Instagram post or reel',
      'A friend or another host',
      'Someone from ${Brand.name} reached out',
      'Somewhere else',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('Google search'));
    await pumpFeatureUi(tester);
    expect(answers, [OrganizerSignupSource.googleSearch]);

    await pump(OrganizerSignupSource.googleSearch);
    expect(find.text('Google search'), findsOneWidget);
    await tester.tap(
      find.descendant(of: field, matching: find.byIcon(CatchIcons.clear)),
    );
    expect(answers, [OrganizerSignupSource.googleSearch, null]);
  });

  group('getting paid', () {
    Future<int> pump(
      WidgetTester tester,
      HostSetupPayoutStatus status, {
      bool pending = false,
    }) async {
      var connects = 0;
      await pumpOnboardingBody(
        tester,
        HostSetupPaymentsBody(
          status: status,
          providerLabel: CatalogPaymentProvider.razorpay.label,
          pending: pending,
          onConnect: () => connects++,
        ),
      );
      final connect = find.byKey(const ValueKey<String>('host-setup-connect'));
      if (connect.evaluate().isNotEmpty) {
        await tester.tap(connect);
      }
      return connects;
    }

    testWidgets('not connected offers Connect Razorpay, costs and the notice', (
      tester,
    ) async {
      expect(await pump(tester, HostSetupPayoutStatus.notConnected), 1);
      expect(find.text('Connect Razorpay'), findsNWidgets(2));
      expect(find.text('What ${Brand.name} costs'), findsOneWidget);
      expect(find.textContaining('Only running free events'), findsOneWidget);
    });

    testWidgets('a stale connection offers Reconnect', (tester) async {
      expect(await pump(tester, HostSetupPayoutStatus.needsReconnect), 1);
      expect(find.text('Reconnect Razorpay'), findsOneWidget);
    });

    testWidgets('connected shows the badge and no button', (tester) async {
      expect(await pump(tester, HostSetupPayoutStatus.connected), 0);
      expect(find.text('Connected'), findsOneWidget);
    });

    testWidgets('only a page with nothing connected is told to skip', (
      tester,
    ) async {
      for (final status in HostSetupPayoutStatus.values) {
        await pump(tester, status);
        final skippable = switch (status) {
          HostSetupPayoutStatus.loading ||
          HostSetupPayoutStatus.connecting ||
          HostSetupPayoutStatus.connected => false,
          _ => true,
        };
        expect(
          find.textContaining('Only running free events'),
          skippable ? findsOneWidget : findsNothing,
          reason: status.name,
        );
      }
    });

    testWidgets('a pending request cannot be sent twice', (tester) async {
      expect(
        await pump(tester, HostSetupPayoutStatus.notConnected, pending: true),
        0,
      );
    });
  });

  group('done', () {
    Future<List<Object>> pump(WidgetTester tester, {String? link}) async {
      final calls = <Object>[];
      await pumpOnboardingBody(
        tester,
        HostSetupDoneBody(
          name: 'Lantern Lane Social',
          live: link != null,
          link: link,
          onCopy: () => calls.add('copy'),
          onNextStep: calls.add,
          onCreateEvent: () => calls.add('event'),
        ),
      );
      return calls;
    }

    testWidgets('a published page shows Live, its link and Copy', (
      tester,
    ) async {
      final calls = await pump(tester, link: '${Brand.webOrigin}/lanternlane');

      expect(find.text('Live'), findsOneWidget);
      expect(find.text('Lantern Lane Social is yours.'), findsOneWidget);
      expect(find.text('${Brand.webOrigin}/lanternlane'), findsOneWidget);

      await tester.tap(find.text('Copy'));
      await tester.tap(find.text('Add your team'));
      await tester.tap(find.text('Create your first event'));
      expect(calls, ['copy', HostSetupNextStep.team, 'event']);
    });

    testWidgets('an unpublished page says when its link comes', (tester) async {
      await pump(tester);

      expect(find.text('Page created'), findsOneWidget);
      expect(
        find.text('Your link appears here once the page is published.'),
        findsOneWidget,
      );
      expect(find.text('Copy'), findsNothing);
      expect(find.text('Put the link in your Instagram bio'), findsOneWidget);
      expect(find.text('Rehearse an event'), findsOneWidget);
    });
  });
}
