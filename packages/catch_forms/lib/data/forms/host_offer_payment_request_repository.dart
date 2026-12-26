import 'package:catch_forms/domain/forms/host_offer_payment_request.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show SendEventOfferPaymentRequestCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_offer_payment_request_repository.g.dart';

const _callable = 'sendEventOfferPaymentRequest';

/// Asks a guest to pay for their offer by the organizer's own payment link
/// or instructions, through the manager-only `sendEventOfferPaymentRequest`
/// callable. The server checks the offer again and sends it once per lane.
class HostOfferPaymentRequestRepository {
  const HostOfferPaymentRequestRepository({required this._functions});

  final FirebaseFunctions _functions;

  /// The words and where they can go. Sends nothing.
  Future<HostOfferPaymentRequest> preview(HostOfferVersion offer) =>
      _call(offer, previewOnly: true);

  Future<HostOfferPaymentRequest> send(HostOfferVersion offer) =>
      _call(offer, previewOnly: false);

  Future<HostOfferPaymentRequest> _call(
    HostOfferVersion offer, {
    required bool previewOnly,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(_callable)
          .call<Object?>(
            SendEventOfferPaymentRequestCallableRequest(
              organizerId: offer.organizerId,
              eventId: offer.eventId,
              contactId: offer.contactId,
              expectedOfferRevision: offer.revision,
              expectedGeneration: offer.generation,
              previewOnly: previewOnly ? true : null,
            ).toJson(),
          );
      return HostOfferPaymentRequest.fromCallableData(
        result.data,
        offerId: offer.offerId,
      );
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: previewOnly
          ? 'preview offer payment request'
          : 'send offer payment request',
      resource: _callable,
    ),
    mapper: mapMissingCallableAsUnavailable,
  );
}

@riverpod
HostOfferPaymentRequestRepository hostOfferPaymentRequestRepository(Ref ref) =>
    HostOfferPaymentRequestRepository(
      functions: ref.watch(firebaseFunctionsProvider),
    );
