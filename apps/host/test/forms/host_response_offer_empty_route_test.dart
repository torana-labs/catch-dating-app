import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/forms/offer_screen.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  required Stream<String?> Function() account,
  String authUid = 'manager',
  String? responseId,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        uidProvider.overrideWith((ref) => account()),
        firebaseAuthProvider.overrideWithValue(
          MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: authUid)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: responseId == null
            ? const HostOfferScreen.query(
                organizerId: 'org',
                formId: 'form',
                query: null,
              )
            : HostOfferScreen(organizerId: 'org', responseId: responseId),
      ),
    ),
  );
  // The outline and the switching message move for as long as they show.
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 150));
}

void main() {
  final l10n = AppLocalizationsEn();

  testWidgets('the query offer opened without its query says nobody was '
      'chosen, leads to the responses and keeps Close', (tester) async {
    await _pump(tester, account: () => Stream.value('manager'));

    expect(find.text(l10n.emptyOfferNobodyChosenTitle), findsOneWidget);
    expect(find.text(l10n.emptyOfferNobodyChosenAction), findsOneWidget);
    expect(findByTooltip(l10n.hostFormsClose), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('while the account is read it draws an outline, not a message', (
    tester,
  ) async {
    await _pump(
      tester,
      account: () => const Stream.empty(),
      responseId: 'response-1',
    );

    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.byType(CatchEmptyState), findsNothing);
    expect(findByTooltip(l10n.hostFormsClose), findsOneWidget);
  });

  testWidgets('an account that could not be read says so and asks again', (
    tester,
  ) async {
    var reads = 0;
    await _pump(
      tester,
      account: () {
        reads++;
        return Stream.error(StateError('offline'));
      },
      responseId: 'response-1',
    );

    expect(find.text(l10n.loadFailedThisOffer), findsOneWidget);
    expect(reads, 1);
    await tester.tap(find.text(l10n.sharedActionTryAgain));
    await pumpFeatureUi(tester);
    expect(reads, 2);
  });

  testWidgets('while accounts switch it says so, and shows no offer', (
    tester,
  ) async {
    await _pump(
      tester,
      account: () => Stream.value('manager'),
      authUid: 'somebody-else',
      responseId: 'response-1',
    );

    expect(find.text(l10n.emptyOfferSwitchingAccountsTitle), findsOneWidget);
    expect(find.text(l10n.emptyOfferSwitchingAccountsBody), findsOneWidget);
    expect(findByTooltip(l10n.hostFormsClose), findsOneWidget);
  });
}
