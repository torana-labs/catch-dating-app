import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// The intents every event preferences command carries. The event's
/// payment link goes as `paymentLink`, never as the deprecated
/// `reusablePaymentPage`.
const eventPreferenceFields = <String>{
  'usualDurationMinutes',
  'preferredVenueId',
  'offerValidityMinutes',
  'collectionPreference',
  'currency',
  'offerMessageTemplate',
  'paymentInstructions',
  'paymentLink',
  'admissionPreset',
  'expectedAmountMinor',
};

/// The resolved payment-link entry a saved snapshot's `preferences` holds,
/// exactly one of them: the deprecated `reusablePaymentPage` the server
/// still writes for older Host builds, or the `paymentLink` entry that
/// replaces it. Either way the link and its source are read from the
/// snapshot's `paymentTerms`.
const _resolvedPaymentLinkKeys = <String>{'reusablePaymentPage', 'paymentLink'};

/// Intents added after the first ten. A command may leave them out (the
/// server reads a missing one as inherit), and a saved snapshot carries them
/// only when the saving command did.
const optionalEventPreferenceFields = <String>{
  'bookingMode',
  'waitlistEnabled',
};

/// Who can book: `anyone`, `followersFirst` or `askFirst` (the host approves
/// each sign-up before the guest books).
const eventBookingModes = <String>{'anyone', 'followersFirst', 'askFirst'};

final _idPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,119}$');
final _requestPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{7,127}$');
final _hashPattern = RegExp(r'^[a-f0-9]{64}$');

/// Parses a Host-entered override before constructing the full ten-field
/// command. URL reuse still requires separate, explicit Host attestation.
Map<String, Object?> privateEventPreferenceSetIntentForInput(
  String field,
  String value,
) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) throw const FormatException('Empty event preference');
  switch (field) {
    case 'usualDurationMinutes':
    case 'offerValidityMinutes':
    case 'expectedAmountMinor':
      final minutesOrAmount = int.tryParse(trimmed);
      if (minutesOrAmount == null) {
        throw const FormatException('Invalid numeric event preference');
      }
      return {'mode': 'set', 'value': minutesOrAmount};
    case 'currency':
      return {'mode': 'set', 'value': trimmed.toUpperCase()};
    case 'paymentLink':
      if (!isCanonicalPublicPaymentPageUrl(trimmed)) {
        throw const FormatException('Invalid event payment link');
      }
      return {'mode': 'set', 'value': PaymentLink.on(trimmed).toJson()};
    default:
      return {'mode': 'set', 'value': trimmed};
  }
}

/// The first ten event-local intentions are required by the command; a null
/// field there has no meaning: inherit, set and clear must remain
/// distinguishable. The optional intents ([bookingMode]) are null when left
/// out.
class PrivateEventPreferenceIntents {
  const PrivateEventPreferenceIntents({
    this.usualDurationMinutes = const EventSetupValue.inherit(),
    this.preferredVenueId = const EventSetupValue.inherit(),
    this.offerValidityMinutes = const EventSetupValue.inherit(),
    this.collectionPreference = const EventSetupValue.inherit(),
    this.currency = const EventSetupValue.inherit(),
    this.offerMessageTemplate = const EventSetupValue.inherit(),
    this.paymentInstructions = const EventSetupValue.inherit(),
    this.paymentLink = const EventSetupValue.inherit(),
    this.admissionPreset = const EventSetupValue.inherit(),
    this.expectedAmountMinor = const EventSetupValue.clear(),
    this.bookingMode,
    this.waitlistEnabled,
  });

  final EventSetupValue<int> usualDurationMinutes;
  final EventSetupValue<String> preferredVenueId;
  final EventSetupValue<int> offerValidityMinutes;
  final EventSetupValue<EventCollectionPreference> collectionPreference;
  final EventSetupValue<String> currency;
  final EventSetupValue<String> offerMessageTemplate;
  final EventSetupValue<String> paymentInstructions;

  /// The event's payment link: inherit the organizer's while it is on, an
  /// own link (always on), or none.
  final EventSetupValue<PaymentLink> paymentLink;
  final EventSetupValue<String> admissionPreset;
  final EventSetupValue<int> expectedAmountMinor;

  /// Null leaves the intent out of the command.
  final EventSetupValue<String>? bookingMode;

  /// Whether the event takes a waitlist when full; null leaves it out.
  final EventSetupValue<bool>? waitlistEnabled;

  /// A copy with the optional intents replaced; null keeps each.
  PrivateEventPreferenceIntents withOptional({
    EventSetupValue<String>? bookingMode,
    EventSetupValue<bool>? waitlistEnabled,
  }) => PrivateEventPreferenceIntents(
    usualDurationMinutes: usualDurationMinutes,
    preferredVenueId: preferredVenueId,
    offerValidityMinutes: offerValidityMinutes,
    collectionPreference: collectionPreference,
    currency: currency,
    offerMessageTemplate: offerMessageTemplate,
    paymentInstructions: paymentInstructions,
    paymentLink: paymentLink,
    admissionPreset: admissionPreset,
    expectedAmountMinor: expectedAmountMinor,
    bookingMode: bookingMode ?? this.bookingMode,
    waitlistEnabled: waitlistEnabled ?? this.waitlistEnabled,
  );

  /// A copy with [bookingMode] replaced.
  PrivateEventPreferenceIntents withBookingMode(
    EventSetupValue<String> value,
  ) => PrivateEventPreferenceIntents(
    usualDurationMinutes: usualDurationMinutes,
    preferredVenueId: preferredVenueId,
    offerValidityMinutes: offerValidityMinutes,
    collectionPreference: collectionPreference,
    currency: currency,
    offerMessageTemplate: offerMessageTemplate,
    paymentInstructions: paymentInstructions,
    paymentLink: paymentLink,
    admissionPreset: admissionPreset,
    expectedAmountMinor: expectedAmountMinor,
    bookingMode: value,
    waitlistEnabled: waitlistEnabled,
  );

  static const _admissionValues = <String>{
    'openCapacity',
    'inviteOnly',
    'balancedSingles',
    'fixedCohortCaps',
  };

  bool get isValid {
    final amount = expectedAmountMinor;
    if (amount.mode == EventSetupValueMode.inherit ||
        (amount.mode == EventSetupValueMode.set &&
            (amount.value == null ||
                amount.value! < 0 ||
                amount.value! > 100000000))) {
      return false;
    }
    try {
      return _hasValidSetValues();
    } catch (_) {
      return false;
    }
  }

  bool _hasValidSetValues() {
    final json = toJson();
    for (final entry in json.entries) {
      final intent = Map<String, Object?>.from(entry.value as Map);
      if (intent['mode'] != 'set') continue;
      final value = intent['value'];
      if (entry.key == 'admissionPreset') {
        if (value is! String || !_admissionValues.contains(value)) return false;
      } else if (entry.key == 'paymentLink') {
        if (!_isOwnPaymentLink(value)) return false;
      } else if (entry.key == 'waitlistEnabled') {
        if (value is! bool) return false;
      } else if (entry.key == 'bookingMode') {
        if (value is! String || !eventBookingModes.contains(value)) {
          return false;
        }
      } else if (entry.key != 'expectedAmountMinor') {
        try {
          ManagerEventSetupPreferences.fromSparseJson({entry.key: value});
        } catch (_) {
          return false;
        }
      }
    }
    return true;
  }

  Map<String, Object?> toJson() => {
    'usualDurationMinutes': usualDurationMinutes.toJson((value) => value),
    'preferredVenueId': preferredVenueId.toJson((value) => value),
    'offerValidityMinutes': offerValidityMinutes.toJson((value) => value),
    'collectionPreference': collectionPreference.toJson((value) => value.name),
    'currency': currency.toJson((value) => value),
    'offerMessageTemplate': offerMessageTemplate.toJson((value) => value),
    'paymentInstructions': paymentInstructions.toJson((value) => value),
    'paymentLink': paymentLink.toJson((value) => value.toJson()),
    'admissionPreset': admissionPreset.toJson((value) => value),
    'expectedAmountMinor': expectedAmountMinor.toJson((value) => value),
    if (bookingMode != null)
      'bookingMode': bookingMode!.toJson((value) => value),
    if (waitlistEnabled != null)
      'waitlistEnabled': waitlistEnabled!.toJson((value) => value),
  };

  factory PrivateEventPreferenceIntents.fromJson(Map<String, Object?> json) {
    final keys = json.keys.toSet();
    if (keys.difference({
          ...eventPreferenceFields,
          ...optionalEventPreferenceFields,
        }).isNotEmpty ||
        !keys.containsAll(eventPreferenceFields)) {
      throw const FormatException('Invalid event preference fields');
    }
    EventSetupValue<T> read<T>(String key, T Function(Object?) decode) {
      final raw = json[key];
      if (raw is! Map) throw const FormatException('Invalid preference intent');
      final intent = Map<String, Object?>.from(raw);
      if (intent.length == 1 && intent['mode'] == 'inherit') {
        return const EventSetupValue.inherit();
      }
      if (intent.length == 1 && intent['mode'] == 'clear') {
        return const EventSetupValue.clear();
      }
      if (intent.length == 2 &&
          intent['mode'] == 'set' &&
          intent.containsKey('value')) {
        return EventSetupValue.set(decode(intent['value']));
      }
      throw const FormatException('Invalid preference intent');
    }

    int integer(Object? value) {
      if (value is! int) {
        throw const FormatException('Invalid integer preference');
      }
      return value;
    }

    bool boolean(Object? value) {
      if (value is! bool) {
        throw const FormatException('Invalid yes or no preference');
      }
      return value;
    }

    String string(Object? value) {
      if (value is! String) {
        throw const FormatException('Invalid text preference');
      }
      return value;
    }

    EventCollectionPreference collection(Object? value) =>
        EventCollectionPreference.values.byName(string(value));
    PaymentLink link(Object? value) {
      if (!_isOwnPaymentLink(value)) {
        throw const FormatException('Invalid event payment link');
      }
      return PaymentLink.on((value! as Map)['url'] as String);
    }

    final intents = PrivateEventPreferenceIntents(
      usualDurationMinutes: read('usualDurationMinutes', integer),
      preferredVenueId: read('preferredVenueId', string),
      offerValidityMinutes: read('offerValidityMinutes', integer),
      collectionPreference: read('collectionPreference', collection),
      currency: read('currency', string),
      offerMessageTemplate: read('offerMessageTemplate', string),
      paymentInstructions: read('paymentInstructions', string),
      paymentLink: read('paymentLink', link),
      admissionPreset: read('admissionPreset', string),
      expectedAmountMinor: read('expectedAmountMinor', integer),
      bookingMode: json.containsKey('bookingMode')
          ? read('bookingMode', string)
          : null,
      waitlistEnabled: json.containsKey('waitlistEnabled')
          ? read('waitlistEnabled', boolean)
          : null,
    );
    if (!intents.isValid) {
      throw const FormatException('Invalid event preferences');
    }
    return intents;
  }
}

/// Manager-only saved event projection. The server returns effective values
/// and their origin; this restores the edit intentions after app restart.
class PrivateEventPreferencesSnapshot {
  const PrivateEventPreferencesSnapshot({
    required this.revision,
    required this.intents,
    required this.resolvedValues,
    required this.paymentTerms,
  });

  final int revision;
  final PrivateEventPreferenceIntents intents;
  final Map<String, Object?> resolvedValues;
  final Map<String, Object?> paymentTerms;

  /// Parses a saved snapshot. Its event payment link and source come from
  /// `paymentTerms.paymentLink` and `paymentTerms.fieldSources.paymentLink`;
  /// terms saved before the link replaced the reusable page (their
  /// `reusablePaymentPage` and its source) read as the same link, and
  /// [paymentTerms] holds them in the current shape. `resolvedValues` keeps
  /// the link as `paymentLink`: `{enabled: true, url}` while on, else null.
  factory PrivateEventPreferencesSnapshot.fromResponse(Object? response) {
    if (response is! Map) {
      throw const FormatException('Invalid event preferences');
    }
    final data = Map<String, Object?>.from(response);
    final revision = data['revision'];
    final rawPreferences = data['preferences'];
    final rawTerms = data['paymentTerms'];
    if (data.length != 3 ||
        revision is! int ||
        revision < 1 ||
        rawPreferences is! Map ||
        rawTerms is! Map) {
      throw const FormatException('Invalid event preferences');
    }
    final preferences = Map<String, Object?>.from(rawPreferences);
    final terms = _currentPaymentTerms(Map<String, Object?>.from(rawTerms));
    final optionalKeys = optionalEventPreferenceFields
        .where(preferences.containsKey)
        .toList(growable: false);
    final linkKeys = _resolvedPaymentLinkKeys
        .where(preferences.containsKey)
        .toList(growable: false);
    if (linkKeys.length != 1 ||
        preferences.keys.toSet().difference({
          ...eventPreferenceFields,
          ...optionalEventPreferenceFields,
          ..._resolvedPaymentLinkKeys,
          'defaultsRevision',
          'defaultsHash',
        }).isNotEmpty ||
        preferences.length !=
            eventPreferenceFields.length + optionalKeys.length + 2 ||
        preferences['defaultsRevision'] is! int ||
        preferences['defaultsHash'] is! String ||
        !_hashPattern.hasMatch(preferences['defaultsHash'] as String) ||
        terms['revision'] != revision ||
        terms['sourceDefaultsHash'] != preferences['defaultsHash'] ||
        terms['sourceDefaultsRevision'] != preferences['defaultsRevision']) {
      throw const FormatException('Invalid event preference snapshot');
    }
    Map<String, Object?> resolvedField(String key) {
      final rawField = preferences[key];
      if (rawField is! Map) {
        throw const FormatException('Invalid resolved field');
      }
      final field = Map<String, Object?>.from(rawField);
      if (field.length != 2 ||
          !field.containsKey('value') ||
          !field.containsKey('source')) {
        throw const FormatException('Invalid resolved field');
      }
      return field;
    }

    Object? intent(String key, Object? source, Object? value) {
      if (source == 'organizer' && key != 'expectedAmountMinor') {
        return {'mode': 'inherit'};
      } else if (source == 'event' && value != null) {
        return {'mode': 'set', 'value': value};
      } else if (source == 'cleared' && value == null) {
        return {'mode': 'clear'};
      }
      throw const FormatException('Invalid preference source');
    }

    final intentsJson = <String, Object?>{};
    final resolvedValues = <String, Object?>{};
    for (final key in [...eventPreferenceFields, ...optionalKeys]) {
      if (key == 'paymentLink') continue;
      final field = resolvedField(key);
      intentsJson[key] = intent(key, field['source'], field['value']);
      resolvedValues[key] = field['value'];
    }
    // The resolved entry only has to be well formed; the terms say what the
    // event's link is.
    resolvedField(linkKeys.single);
    final link = PaymentLink.fromJson(terms['paymentLink']);
    final fieldSources = terms['fieldSources'];
    if (link.enabled != (link.url != null) || fieldSources is! Map) {
      throw const FormatException('Invalid event payment link');
    }
    final linkValue = link.enabled ? link.toJson() : null;
    intentsJson['paymentLink'] = intent(
      'paymentLink',
      fieldSources['paymentLink'],
      linkValue,
    );
    resolvedValues['paymentLink'] = linkValue;
    return PrivateEventPreferencesSnapshot(
      revision: revision,
      intents: PrivateEventPreferenceIntents.fromJson(intentsJson),
      resolvedValues: resolvedValues,
      paymentTerms: terms,
    );
  }
}

/// [terms] in the current shape. Terms saved before the payment link
/// replaced the reusable page carry `reusablePaymentPage` (the attested page
/// or null) and `fieldSources.reusablePaymentPage`; they read as
/// `paymentLink` on with the page's url, or off, under the same source, as
/// the server reads them. Anything else is returned unchanged for the
/// snapshot parser to judge.
Map<String, Object?> _currentPaymentTerms(Map<String, Object?> terms) {
  final sources = terms['fieldSources'];
  if (terms.containsKey('paymentLink') ||
      !terms.containsKey('reusablePaymentPage') ||
      sources is! Map ||
      sources.containsKey('paymentLink') ||
      !sources.containsKey('reusablePaymentPage')) {
    return terms;
  }
  final page = terms['reusablePaymentPage'];
  final PaymentLink link;
  if (page == null) {
    link = PaymentLink.off;
  } else if (isLegacyReusablePaymentPage(page)) {
    link = PaymentLink.on((page as Map)['url'] as String);
  } else {
    return terms;
  }
  final current = Map<String, Object?>.from(terms)
    ..remove('reusablePaymentPage');
  final currentSources = Map<String, Object?>.from(sources);
  final source = currentSources.remove('reusablePaymentPage');
  return {
    ...current,
    'paymentLink': link.toJson(),
    'fieldSources': {...currentSources, 'paymentLink': source},
  };
}

/// An event's own payment link as an intent value: exactly
/// `{enabled: true, url}` with a canonical url.
bool _isOwnPaymentLink(Object? value) =>
    value is Map &&
    value.length == 2 &&
    value['enabled'] == true &&
    value['url'] is String &&
    isCanonicalPublicPaymentPageUrl(value['url'] as String);

class PrivateEventPreferencesUpdateRequest {
  const PrivateEventPreferencesUpdateRequest({
    required this.organizerId,
    required this.eventId,
    required this.requestId,
    required this.expectedSetupRevision,
    required this.expectedPreferencesRevision,
    required this.reviewedDefaultsHash,
    required this.intents,
    this.expectedActorUid,
  });

  final String? expectedActorUid;
  final String organizerId;
  final String eventId;
  final String requestId;
  final int expectedSetupRevision;
  final int expectedPreferencesRevision;
  final String reviewedDefaultsHash;
  final PrivateEventPreferenceIntents intents;

  bool get isValid =>
      (expectedActorUid == null || _idPattern.hasMatch(expectedActorUid!)) &&
      _idPattern.hasMatch(organizerId) &&
      _idPattern.hasMatch(eventId) &&
      _requestPattern.hasMatch(requestId) &&
      expectedSetupRevision >= 1 &&
      expectedSetupRevision <= 1000000000 &&
      expectedPreferencesRevision >= 0 &&
      expectedPreferencesRevision <= 1000000000 &&
      _hashPattern.hasMatch(reviewedDefaultsHash) &&
      intents.isValid;

  Map<String, Object?> toJson() => {
    if (expectedActorUid != null) 'expectedActorUid': expectedActorUid,
    'organizerId': organizerId,
    'eventId': eventId,
    'requestId': requestId,
    'expectedSetupRevision': expectedSetupRevision,
    'expectedPreferencesRevision': expectedPreferencesRevision,
    'reviewedDefaultsHash': reviewedDefaultsHash,
    'intents': intents.toJson(),
  };

  factory PrivateEventPreferencesUpdateRequest.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawIntents = json['intents'];
    if (rawIntents is! Map) {
      throw const FormatException('Invalid preferences command');
    }
    final request = PrivateEventPreferencesUpdateRequest(
      expectedActorUid: json['expectedActorUid'] as String?,
      organizerId: json['organizerId'] as String,
      eventId: json['eventId'] as String,
      requestId: json['requestId'] as String,
      expectedSetupRevision: json['expectedSetupRevision'] as int,
      expectedPreferencesRevision: json['expectedPreferencesRevision'] as int,
      reviewedDefaultsHash: json['reviewedDefaultsHash'] as String,
      intents: PrivateEventPreferenceIntents.fromJson(
        Map<String, Object?>.from(rawIntents),
      ),
    );
    if (!request.isValid) {
      throw const FormatException('Invalid preferences command');
    }
    return request;
  }
}

class PrivateEventPreferencesRepository {
  const PrivateEventPreferencesRepository(this._functions);

  final FirebaseFunctions _functions;

  Future<PrivateEventCreateReceipt> update(
    PrivateEventPreferencesUpdateRequest request,
  ) {
    if (!request.isValid) throw ArgumentError.value(request, 'request');
    return withBackendErrorContext(
      () async {
        final response = await _functions
            .httpsCallable('updatePrivateEventPreferences')
            .call<Object?>(request.toJson());
        final receipt = PrivateEventCreateReceipt.fromResponse(response.data);
        if (receipt.eventId != request.eventId ||
            receipt.setupRevision <= request.expectedSetupRevision) {
          throw const FormatException(
            'Preferences receipt changed event identity',
          );
        }
        return receipt;
      },
      context: const BackendErrorContext(
        service: BackendService.functions,
        action: 'update private event preferences',
        resource: 'updatePrivateEventPreferences',
      ),
    );
  }
}
