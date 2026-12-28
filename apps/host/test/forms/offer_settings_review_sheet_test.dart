import 'package:catch_events/data/private_event_preferences_repository.dart';
import 'package:catch_forms/data/event_offer_preferences_repository.dart';
import 'package:catch_host_app/forms/offer_settings_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final hash = List.filled(64, 'a').join();
  final request = EventOfferPreferencesUpdateRequest(
    organizerId: 'org-1',
    eventId: 'event-1',
    requestId: 'review-request-1',
    expectedEventSourceRevision: 8,
    expectedPreferencesRevision: 0,
    reviewedDefaultsHash: hash,
    intents: const PrivateEventPreferenceIntents(),
  );
  const candidate = PrivateEventPreferencesSnapshot(
    revision: 1,
    intents: PrivateEventPreferenceIntents(),
    resolvedValues: {'expectedAmountMinor': 150000, 'currency': 'INR'},
    paymentTerms: {},
  );

  Future<void> show(WidgetTester tester, EventOffersAlreadyMade? existing) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: HostOfferSettingsReviewSheet(
              review: EventOfferPreferencesPreview(
                request: request,
                current: null,
                candidate: candidate,
                existingOffers: existing,
              ),
              summary: '₹1,500',
            ),
          ),
        ),
      );

  for (final (name, existing, text) in [
    (
      'no offers',
      const EventOffersAlreadyMade(offered: 0, drafts: 0),
      'No guest has an open offer yet.',
    ),
    (
      'one offer',
      const EventOffersAlreadyMade(offered: 1, drafts: 0),
      '1 guest already has an open offer and keeps its terms.',
    ),
    (
      'offers and an unsent one',
      const EventOffersAlreadyMade(offered: 3, drafts: 1),
      '3 guests already have open offers and keep their terms. '
          '1 unsent offer needs checking again before you send it.',
    ),
    (
      'only unsent offers',
      const EventOffersAlreadyMade(offered: 0, drafts: 2),
      '2 unsent offers need checking again before you send them.',
    ),
    (
      'offers the server did not count',
      null,
      'These settings apply to future offers. '
          'Existing offers keep their recorded terms.',
    ),
  ]) {
    testWidgets('the review of new payment terms names $name', (tester) async {
      await show(tester, existing);
      expect(find.text(text), findsOneWidget);
    });
  }

  test('a count that makes no sense is refused', () {
    expect(EventOffersAlreadyMade.fromResponse(null), isNull);
    for (final value in [
      {'offered': -1, 'drafts': 0},
      {'offered': 1},
      'three',
    ]) {
      expect(
        () => EventOffersAlreadyMade.fromResponse(value),
        throwsFormatException,
      );
    }
  });
}
