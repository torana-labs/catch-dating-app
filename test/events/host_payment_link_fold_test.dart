import 'dart:convert';

import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/private_event_preferences_journal.dart';
import 'package:catch_events/data/private_event_preferences_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_forms/data/event_offer_preferences_journal.dart';
import 'package:catch_forms/data/event_offer_preferences_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Host build that reads and writes the organizer's payment link as
/// `collectionMethods.paymentLink` (#2986 step 3): defaults view parsing,
/// the defaults save, the event intent and both event payment-term shapes.
void main() {
  final hash = List.filled(64, 'a').join();
  const url = 'https://pay.example.com/sunrise-club';
  const deprecatedPage = {'url': url, 'reusableForEvents': true};
  const methodsJson = {
    'paymentLink': {'enabled': true, 'url': url},
    'localTransfer': {'enabled': true, 'rail': 'upi', 'payee': 'host@okbank'},
    'cash': {'enabled': true},
  };

  Map<String, Object?> projection([
    Map<String, Object?> preferences = const {},
  ]) => {
    'organizerId': 'club-1',
    'city': {'cityId': 'in-mh-mumbai', 'marketId': 'in-mh-mumbai'},
    'timezone': null,
    'organizerDefaultsRevision': 2,
    'basicsReviewedHash': hash,
    'preferencesRevision': 2,
    'preferences': preferences,
    'preferencesHash': hash,
    'reviewedDefaultsHash': hash,
  };

  Map<String, Object?> viewDoc({
    Map<String, Object?> preferences = const {},
    Object? collectionMethods = methodsJson,
    bool withMethods = true,
  }) => {
    'schemaVersion': 1,
    'organizerId': 'club-1',
    'revision': 4,
    'evaluatedAt': Timestamp.fromMillisecondsSinceEpoch(1790000000000),
    'sourceCoverage': 'complete',
    'incompleteSource': null,
    'view': projection(preferences),
    if (withMethods) 'collectionMethods': collectionMethods,
  };

  ManagerEventSetupDefaultsView parse(Map<String, Object?> data) =>
      ManagerEventSetupDefaultsView.fromFirestore(
        organizerId: 'club-1',
        data: data,
      );

  group('defaults view', () {
    test('reads the top-level collection methods beside the view', () {
      final view = parse(
        viewDoc(preferences: {'reusablePaymentPage': deprecatedPage}),
      );
      expect(view.isComplete, isTrue);
      expect(view.collectionMethods.paymentLink, const PaymentLink.on(url));
      expect(
        view.collectionMethods.localTransfer,
        const LocalTransferMethod(
          enabled: true,
          rail: 'upi',
          payee: 'host@okbank',
        ),
      );
      expect(view.collectionMethods.cashEnabled, isTrue);
      expect(view.collectionMethods.toJson(), methodsJson);
      // The deprecated page is checked and dropped from the preferences.
      expect(view.defaults!.preferences.toSparseJson(), isEmpty);
    });

    test('a view written before the field reads as every method off', () {
      final view = parse(viewDoc(withMethods: false));
      expect(view.isComplete, isTrue);
      expect(view.collectionMethods, OrganizerCollectionMethods.allOff);
      expect(view.collectionMethods.paymentLink, PaymentLink.off);
      expect(view.collectionMethods.cashEnabled, isFalse);
    });

    test('such a view still shows the link its deprecated page names', () {
      final view = parse(
        viewDoc(
          withMethods: false,
          preferences: {'reusablePaymentPage': deprecatedPage},
        ),
      );
      expect(
        view.collectionMethods,
        const OrganizerCollectionMethods(paymentLink: PaymentLink.on(url)),
      );
    });

    test('malformed collection methods are refused', () {
      for (final methods in <Object?>[
        null,
        {...methodsJson, 'providerCheckout': true},
        {
          ...methodsJson,
          'paymentLink': {'enabled': true, 'url': null},
        },
        {
          ...methodsJson,
          'paymentLink': {'enabled': true, 'url': 'http://pay.example.com'},
        },
        {
          ...methodsJson,
          'cash': {'enabled': true, 'note': 'door'},
        },
      ]) {
        expect(
          () => parse(viewDoc(collectionMethods: methods)),
          throwsFormatException,
          reason: '$methods',
        );
      }
    });
  });

  group('defaults save', () {
    final view = parse(
      viewDoc(preferences: {'reusablePaymentPage': deprecatedPage}),
    );

    test('a link change sends only collectionMethods, whole', () {
      final next = view.collectionMethods.withPaymentLink(
        const PaymentLink.on('https://pay.example.com/moonrise-club'),
      );
      final request =
          ManagerEventSetupDefaultsUpdateRequest.forCollectionMethods(
            current: view.requireDefaults(),
            currentMethods: view.collectionMethods,
            requestId: 'link-change-1',
            next: next,
          );
      expect(request.isValid, isTrue);
      expect(request.expectedRevision, 2);
      expect(request.reviewedDefaultsHash, hash);
      expect(request.changes, {
        'collectionMethods': {
          'mode': 'set',
          'value': {
            'paymentLink': {
              'enabled': true,
              'url': 'https://pay.example.com/moonrise-club',
            },
            'localTransfer': methodsJson['localTransfer'],
            'cash': {'enabled': true},
          },
        },
      });
      expect(
        ManagerEventSetupDefaultsUpdateRequest.fromJson(
          request.toJson(),
        ).toJson(),
        request.toJson(),
      );
    });

    test('turning the link off keeps the other methods', () {
      final request =
          ManagerEventSetupDefaultsUpdateRequest.forCollectionMethods(
            current: view.requireDefaults(),
            currentMethods: view.collectionMethods,
            requestId: 'link-off-1',
            next: view.collectionMethods.withPaymentLink(PaymentLink.off),
          );
      final value =
          (request.changes['collectionMethods']! as Map)['value'] as Map;
      expect(value['paymentLink'], {'enabled': false, 'url': null});
      expect(value['localTransfer'], methodsJson['localTransfer']);
      expect(value['cash'], {'enabled': true});
    });

    test('unchanged methods send nothing', () {
      final request =
          ManagerEventSetupDefaultsUpdateRequest.forCollectionMethods(
            current: view.requireDefaults(),
            currentMethods: view.collectionMethods,
            requestId: 'link-same-1',
            next: view.collectionMethods,
          );
      expect(request.changes, isEmpty);
    });

    test('other defaults never carry the deprecated page', () {
      final current = view.requireDefaults();
      final request = ManagerEventSetupDefaultsUpdateRequest.forChange(
        current: current,
        requestId: 'currency-1',
        next: current.preferences.copyWith(currency: 'INR'),
      );
      expect(request.changes, {
        'currency': {'mode': 'set', 'value': 'INR'},
      });
    });

    test('the deprecated page, or a cleared method set, is not a valid '
        'command', () {
      ManagerEventSetupDefaultsUpdateRequest command(
        Map<String, Object?> changes,
      ) => ManagerEventSetupDefaultsUpdateRequest(
        organizerId: 'club-1',
        requestId: 'command-1',
        expectedRevision: 2,
        reviewedDefaultsHash: hash,
        changes: changes,
      );
      expect(
        command({
          'reusablePaymentPage': {'mode': 'set', 'value': deprecatedPage},
        }).isValid,
        isFalse,
      );
      expect(
        command({
          'collectionMethods': {'mode': 'clear'},
        }).isValid,
        isFalse,
      );
      expect(
        command({
          'collectionMethods': {
            'mode': 'set',
            'value': {...methodsJson, 'extra': true},
          },
        }).isValid,
        isFalse,
      );
    });
  });

  group('event intents', () {
    test('an own link goes as the paymentLink intent', () {
      const intents = PrivateEventPreferenceIntents(
        paymentLink: EventSetupValue.set(PaymentLink.on(url)),
      );
      final json = intents.toJson();
      expect(intents.isValid, isTrue);
      expect(json.containsKey('reusablePaymentPage'), isFalse);
      expect(json['paymentLink'], {
        'mode': 'set',
        'value': {'enabled': true, 'url': url},
      });
      expect(PrivateEventPreferenceIntents.fromJson(json).toJson(), json);
      expect(const PrivateEventPreferenceIntents().toJson()['paymentLink'], {
        'mode': 'inherit',
      });
    });

    test('a link that is off or not canonical is not an own link', () {
      for (final link in const [
        PaymentLink.off,
        PaymentLink.on('http://pay.example.com/sunrise-club'),
      ]) {
        expect(
          PrivateEventPreferenceIntents(
            paymentLink: EventSetupValue.set(link),
          ).isValid,
          isFalse,
          reason: '$link',
        );
      }
    });

    test('the deprecated reusablePaymentPage intent is refused', () {
      final json = const PrivateEventPreferenceIntents().toJson()
        ..remove('paymentLink')
        ..['reusablePaymentPage'] = {'mode': 'inherit'};
      expect(
        () => PrivateEventPreferenceIntents.fromJson(json),
        throwsFormatException,
      );
    });
  });

  group('event payment terms', () {
    Map<String, Object?> field(String source, [Object? value]) => {
      'value': value,
      'source': source,
    };

    Map<String, Object?> snapshot({
      required Map<String, Object?> linkTerms,
      Map<String, Object?>? resolvedLink,
      Map<String, Object?> extraPreferences = const {},
    }) => {
      'revision': 3,
      'preferences': {
        'defaultsRevision': 2,
        'defaultsHash': hash,
        'usualDurationMinutes': field('organizer'),
        'preferredVenueId': field('organizer'),
        'offerValidityMinutes': field('event', 1440),
        'collectionPreference': field('event', 'reusablePage'),
        'currency': field('event', 'INR'),
        'offerMessageTemplate': field('cleared'),
        'paymentInstructions': field('cleared'),
        'admissionPreset': field('organizer', 'openCapacity'),
        'expectedAmountMinor': field('event', 50000),
        'reusablePaymentPage': ?resolvedLink,
        ...extraPreferences,
      },
      'paymentTerms': {
        'revision': 3,
        'preferredCollection': 'reusablePage',
        'paymentInstructions': null,
        'expectedAmountMinor': 50000,
        'currency': 'INR',
        'offerValidityMinutes': 1440,
        'offerMessageTemplate': null,
        'sourceDefaultsRevision': 2,
        'sourceDefaultsHash': hash,
        ...linkTerms,
      },
    };

    Map<String, Object?> sources(String key, String source) => {
      'fieldSources': {
        'preferredCollection': 'event',
        key: source,
        'paymentInstructions': 'cleared',
        'expectedAmountMinor': 'event',
        'currency': 'event',
        'offerValidityMinutes': 'event',
        'offerMessageTemplate': 'cleared',
      },
    };

    test('the link and its source come from paymentTerms.paymentLink', () {
      final read = PrivateEventPreferencesSnapshot.fromResponse(
        snapshot(
          resolvedLink: field('event', deprecatedPage),
          linkTerms: {
            'paymentLink': {'enabled': true, 'url': url},
            ...sources('paymentLink', 'event'),
          },
        ),
      );
      expect(read.intents.paymentLink.mode, EventSetupValueMode.set);
      expect(read.intents.paymentLink.value, const PaymentLink.on(url));
      expect(read.resolvedValues['paymentLink'], {'enabled': true, 'url': url});
      expect(read.resolvedValues.containsKey('reusablePaymentPage'), isFalse);
    });

    test('an organizer source inherits, and the link may be off', () {
      final read = PrivateEventPreferencesSnapshot.fromResponse(
        snapshot(
          resolvedLink: field('organizer'),
          linkTerms: {
            'paymentLink': {'enabled': false, 'url': null},
            ...sources('paymentLink', 'organizer'),
          },
        ),
      );
      expect(read.intents.paymentLink.mode, EventSetupValueMode.inherit);
      expect(read.resolvedValues['paymentLink'], isNull);
    });

    test('old-shape terms read as the same link, in the current shape', () {
      final read = PrivateEventPreferencesSnapshot.fromResponse(
        snapshot(
          resolvedLink: field('event', deprecatedPage),
          linkTerms: {
            'reusablePaymentPage': deprecatedPage,
            ...sources('reusablePaymentPage', 'event'),
          },
        ),
      );
      expect(read.intents.paymentLink.value, const PaymentLink.on(url));
      expect(read.paymentTerms['paymentLink'], {'enabled': true, 'url': url});
      expect(read.paymentTerms.containsKey('reusablePaymentPage'), isFalse);
      expect(
        (read.paymentTerms['fieldSources']! as Map)['paymentLink'],
        'event',
      );

      final cleared = PrivateEventPreferencesSnapshot.fromResponse(
        snapshot(
          resolvedLink: field('cleared'),
          linkTerms: {
            'reusablePaymentPage': null,
            ...sources('reusablePaymentPage', 'cleared'),
          },
        ),
      );
      expect(cleared.intents.paymentLink.mode, EventSetupValueMode.clear);
    });

    test('a resolved paymentLink entry in place of the page is read', () {
      final read = PrivateEventPreferencesSnapshot.fromResponse(
        snapshot(
          extraPreferences: {
            'paymentLink': field('event', {'enabled': true, 'url': url}),
          },
          linkTerms: {
            'paymentLink': {'enabled': true, 'url': url},
            ...sources('paymentLink', 'event'),
          },
        ),
      );
      expect(read.intents.paymentLink.value, const PaymentLink.on(url));
    });

    test('the strict snapshot parser still refuses unknown keys', () {
      final linkTerms = {
        'paymentLink': {'enabled': true, 'url': url},
        ...sources('paymentLink', 'event'),
      };
      for (final response in [
        snapshot(
          resolvedLink: field('event', deprecatedPage),
          linkTerms: linkTerms,
          extraPreferences: {'collectionMethods': field('organizer')},
        ),
        // Both resolved link entries at once.
        snapshot(
          resolvedLink: field('event', deprecatedPage),
          linkTerms: linkTerms,
          extraPreferences: {'paymentLink': field('event')},
        ),
        // Neither.
        snapshot(linkTerms: linkTerms),
        // On without a url.
        snapshot(
          resolvedLink: field('event', deprecatedPage),
          linkTerms: {
            ...linkTerms,
            'paymentLink': {'enabled': true, 'url': null},
          },
        ),
      ]) {
        expect(
          () => PrivateEventPreferencesSnapshot.fromResponse(response),
          throwsFormatException,
        );
      }
    });
  });

  group('strict defaults parsers', () {
    test('preferences refuse unknown keys, collectionMethods included', () {
      for (final key in ['collectionMethods', 'paymentLink', 'unknown']) {
        expect(
          () => ManagerEventSetupPreferences.fromSparseJson({
            key: {'enabled': false},
          }),
          throwsFormatException,
          reason: key,
        );
      }
    });

    test('the projection refuses unknown keys, collectionMethods included', () {
      expect(
        ManagerEventSetupDefaults.fromResponse(
          projection({'reusablePaymentPage': deprecatedPage}),
        ).preferences.toSparseJson(),
        isEmpty,
      );
      for (final key in ['collectionMethods', 'unknown']) {
        expect(
          () => ManagerEventSetupDefaults.fromResponse({
            ...projection(),
            key: methodsJson,
          }),
          throwsFormatException,
          reason: key,
        );
      }
    });
  });

  group('journals', () {
    const defaultsKey = 'manager_event_setup_defaults_host-1_club-1';
    const eventKey = 'private_event_preferences_host-1_club-1_event-1';
    const offerKey = 'event_offer_preferences_host-1_club-1_event-1';
    const defaultsJournal = ManagerEventSetupDefaultsJournal();
    const eventJournal = PrivateEventPreferencesJournal();
    const offerJournal = EventOfferPreferencesJournal();
    const intents = PrivateEventPreferenceIntents(
      paymentLink: EventSetupValue.set(PaymentLink.on(url)),
    );

    // What a build before the payment link journaled: the page as a change
    // or an intent, with the rest of its command.
    final legacyDefaults = jsonEncode({
      'organizerId': 'club-1',
      'requestId': 'legacy-page-1',
      'expectedRevision': 2,
      'reviewedDefaultsHash': hash,
      'changes': {
        'reusablePaymentPage': {'mode': 'set', 'value': deprecatedPage},
      },
    });
    Map<String, Object?> legacyIntents() =>
        const PrivateEventPreferenceIntents().toJson()
          ..remove('paymentLink')
          ..['reusablePaymentPage'] = {'mode': 'set', 'value': deprecatedPage};
    final legacyEvent = jsonEncode({
      'organizerId': 'club-1',
      'eventId': 'event-1',
      'requestId': 'legacy-page-2',
      'expectedSetupRevision': 1,
      'expectedPreferencesRevision': 0,
      'reviewedDefaultsHash': hash,
      'intents': legacyIntents(),
    });
    final legacyOffer = jsonEncode({
      'organizerId': 'club-1',
      'eventId': 'event-1',
      'requestId': 'legacy-page-3',
      'expectedEventSourceRevision': 1,
      'expectedPreferencesRevision': 0,
      'reviewedDefaultsHash': hash,
      'intents': legacyIntents(),
    });
    // Readable JSON that is not a valid command: no payment page in it.
    final unreadable = jsonEncode({
      'organizerId': 'club-1',
      'requestId': 'broken-1',
      'changes': 'currency',
    });

    final defaultsSave = ManagerEventSetupDefaultsUpdateRequest(
      organizerId: 'club-1',
      requestId: 'link-save-1',
      expectedRevision: 2,
      reviewedDefaultsHash: hash,
      changes: {
        'collectionMethods': {'mode': 'set', 'value': methodsJson},
      },
    );
    final eventSave = PrivateEventPreferencesUpdateRequest(
      organizerId: 'club-1',
      eventId: 'event-1',
      requestId: 'link-save-2',
      expectedSetupRevision: 1,
      expectedPreferencesRevision: 0,
      reviewedDefaultsHash: hash,
      intents: intents,
    );
    final offerSave = EventOfferPreferencesUpdateRequest(
      organizerId: 'club-1',
      eventId: 'event-1',
      requestId: 'link-save-3',
      expectedEventSourceRevision: 1,
      expectedPreferencesRevision: 0,
      reviewedDefaultsHash: hash,
      intents: intents,
    );

    test(
      'an old-build defaults save is settled and no longer blocks',
      () async {
        SharedPreferences.setMockInitialValues({defaultsKey: legacyDefaults});
        expect(
          await defaultsJournal.load(userId: 'host-1', organizerId: 'club-1'),
          isNull,
        );
        expect(
          (await SharedPreferences.getInstance()).getString(defaultsKey),
          isNull,
        );
        // A save made before the screen loaded the journal is not blocked.
        SharedPreferences.setMockInitialValues({defaultsKey: legacyDefaults});
        await defaultsJournal.save(userId: 'host-1', request: defaultsSave);
        expect(
          (await defaultsJournal.load(
            userId: 'host-1',
            organizerId: 'club-1',
          ))?.toJson(),
          defaultsSave.toJson(),
        );
      },
    );

    test(
      'an old-build event or offer save is settled and no longer blocks',
      () async {
        SharedPreferences.setMockInitialValues({
          eventKey: legacyEvent,
          offerKey: legacyOffer,
        });
        expect(
          await eventJournal.load(
            userId: 'host-1',
            organizerId: 'club-1',
            eventId: 'event-1',
          ),
          isNull,
        );
        expect(
          await offerJournal.load(
            userId: 'host-1',
            organizerId: 'club-1',
            eventId: 'event-1',
          ),
          isNull,
        );
        SharedPreferences.setMockInitialValues({
          eventKey: legacyEvent,
          offerKey: legacyOffer,
        });
        await eventJournal.save(userId: 'host-1', request: eventSave);
        await offerJournal.save(userId: 'host-1', request: offerSave);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(eventKey), jsonEncode(eventSave.toJson()));
        expect(prefs.getString(offerKey), jsonEncode(offerSave.toJson()));
      },
    );

    test('a genuinely unreadable entry still blocks, as before', () async {
      SharedPreferences.setMockInitialValues({
        defaultsKey: unreadable,
        eventKey: unreadable,
        offerKey: unreadable,
      });
      await expectLater(
        defaultsJournal.load(userId: 'host-1', organizerId: 'club-1'),
        throwsA(anything),
      );
      await expectLater(
        defaultsJournal.save(userId: 'host-1', request: defaultsSave),
        throwsA(anything),
      );
      await expectLater(
        eventJournal.load(
          userId: 'host-1',
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        throwsA(anything),
      );
      await expectLater(
        eventJournal.save(userId: 'host-1', request: eventSave),
        throwsA(anything),
      );
      await expectLater(
        offerJournal.save(userId: 'host-1', request: offerSave),
        throwsA(anything),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(defaultsKey), unreadable);
      expect(prefs.getString(eventKey), unreadable);
      expect(prefs.getString(offerKey), unreadable);
      expect(isLegacyPaymentPageCommand('not json'), isFalse);
    });
  });
}
