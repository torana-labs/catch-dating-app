import 'package:catch_forms/data/forms/host_offer_payment_request_repository.dart';
import 'package:catch_forms/domain/forms/host_offer_payment_request.dart';
import 'package:catch_test_support/contract_schemas.dart';
import 'package:catch_test_support/payments/payment_test_fakes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';

const HostOfferVersion _offer = (
  offerId: 'offer-1',
  organizerId: 'org-1',
  eventId: 'event-1',
  contactId: 'contact-1',
  revision: 3,
  generation: 2,
);

Map<String, Object?> _answer(
  String email,
  String whatsapp, {
  bool preview = false,
}) => {
  'offerId': 'offer-1',
  if (preview) 'message': 'Hi Asha',
  'lanes': [
    {'lane': 'email', 'status': email},
    {'lane': 'whatsapp', 'status': whatsapp},
  ],
};

void _expectValid(String schemaName, Object? value) {
  final result = JsonSchema.create(contractSchema(schemaName)).validate(value);
  expect(result.isValid, isTrue, reason: '${result.errors}');
}

void main() {
  late TestHttpsCallable callable;
  late HostOfferPaymentRequestRepository repository;

  setUp(() {
    final functions = TestFirebaseFunctions();
    callable =
        functions.httpsCallable('sendEventOfferPaymentRequest')
            as TestHttpsCallable;
    repository = HostOfferPaymentRequestRepository(functions: functions);
  });

  test('a preview asks for no sending; a send does not carry the '
      'preview mark', () async {
    callable.resultData = _answer('ready', 'off', preview: true);
    final preview = await repository.preview(_offer);
    expect(preview.message, 'Hi Asha');
    expect(preview.available, isTrue);
    expect(preview.lanesWith(HostPaymentRequestStatus.ready), [
      HostPaymentRequestLane.email,
    ]);

    callable.resultData = _answer('queued', 'alreadyRequested');
    final sent = await repository.send(_offer);
    expect(sent.message, isNull);
    expect(sent.sentTo, HostPaymentRequestLane.values);

    final [asked, sending] = callable.calls.cast<Map<String, Object?>>();
    expect(asked['previewOnly'], isTrue);
    expect(sending.containsKey('previewOnly'), isFalse);
    for (final payload in [asked, sending]) {
      _expectValid('SendEventOfferPaymentRequestCallablePayload', payload);
      expect(payload['expectedOfferRevision'], 3);
      expect(payload['expectedGeneration'], 2);
    }
    _expectValid(
      'SendEventOfferPaymentRequestCallableResponse',
      _answer('ready', 'off', preview: true),
    );
  });

  test('with every lane off there is nothing to offer the host', () async {
    callable.resultData = _answer('off', 'off', preview: true);
    expect((await repository.preview(_offer)).available, isFalse);
  });

  test('refuses another offer, an unknown status or a missing lane', () {
    for (final data in [
      {..._answer('ready', 'ready'), 'offerId': 'offer-2'},
      _answer('ready', 'maybe'),
      {
        'offerId': 'offer-1',
        'lanes': [
          {'lane': 'email', 'status': 'ready'},
        ],
      },
      null,
    ]) {
      expect(
        () =>
            HostOfferPaymentRequest.fromCallableData(data, offerId: 'offer-1'),
        throwsFormatException,
      );
    }
  });
}
