import 'package:catch_forms/data/forms/host_offer_payment_request_repository.dart';
import 'package:catch_forms/domain/forms/host_offer_payment_request.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'offer_payment_request_controller.g.dart';

/// One offer's payment request: its preview when the offer opens, then where
/// it went. A changed offer is a new version, so it is previewed again.
@riverpod
class HostOfferPaymentRequestController
    extends _$HostOfferPaymentRequestController {
  static final sendMutation = Mutation<void>();

  @override
  Future<HostOfferPaymentRequest> build(HostOfferVersion offer) =>
      ref.watch(hostOfferPaymentRequestRepositoryProvider).preview(offer);

  /// Sends it. Asking again is safe: the server sends once per lane.
  Future<void> send() async {
    final before = await future;
    final sent = await ref
        .read(hostOfferPaymentRequestRepositoryProvider)
        .send(offer);
    if (ref.mounted) state = AsyncData(sent.withMessage(before.message));
  }
}
