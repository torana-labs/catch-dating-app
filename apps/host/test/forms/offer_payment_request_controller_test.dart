import 'package:catch_forms/data/forms/host_offer_payment_request_repository.dart';
import 'package:catch_forms/domain/forms/host_offer_payment_request.dart';
import 'package:catch_host_app/forms/offer_payment_request_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const HostOfferVersion _offer = (
  offerId: 'offer-1',
  organizerId: 'org-1',
  eventId: 'event-1',
  contactId: 'contact-1',
  revision: 1,
  generation: 1,
);

HostOfferPaymentRequest _request(
  HostPaymentRequestStatus status, [
  String? message,
]) => HostOfferPaymentRequest(
  lanes: {for (final lane in HostPaymentRequestLane.values) lane: status},
  message: message,
);

class _Repository extends Fake implements HostOfferPaymentRequestRepository {
  int sends = 0;
  Object? sendError;

  @override
  Future<HostOfferPaymentRequest> preview(HostOfferVersion offer) async =>
      _request(HostPaymentRequestStatus.ready, 'Hi Asha');

  @override
  Future<HostOfferPaymentRequest> send(HostOfferVersion offer) async {
    sends++;
    if (sendError case final error?) throw error;
    return _request(HostPaymentRequestStatus.queued);
  }
}

void main() {
  late _Repository repository;
  late ProviderContainer container;
  final provider = hostOfferPaymentRequestControllerProvider(_offer);

  setUp(() {
    repository = _Repository();
    container = ProviderContainer.test(
      overrides: [
        hostOfferPaymentRequestRepositoryProvider.overrideWithValue(repository),
      ],
    )..listen(provider, (_, _) {});
  });

  test('opening an offer previews it and sends nothing', () async {
    final request = await container.read(provider.future);
    expect(request.message, 'Hi Asha');
    expect(request.sentTo, isEmpty);
    expect(repository.sends, 0);
  });

  test('sending says where it went and keeps the words', () async {
    await container.read(provider.notifier).send();
    final request = container.read(provider).requireValue;
    expect(repository.sends, 1);
    expect(request.sentTo, HostPaymentRequestLane.values);
    expect(request.message, 'Hi Asha');
  });

  test('a failed send leaves it ready to try again', () async {
    repository.sendError = StateError('offline');
    await expectLater(
      container.read(provider.notifier).send(),
      throwsStateError,
    );
    final request = container.read(provider).requireValue;
    expect(request.lanesWith(HostPaymentRequestStatus.ready), isNotEmpty);
  });
}
