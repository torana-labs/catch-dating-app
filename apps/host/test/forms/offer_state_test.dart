import 'package:catch_host_app/forms/offer_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an offer without an event to choose has nothing to send', () {
    bool nothing({
      HostOfferStage stage = HostOfferStage.events,
      bool failed = false,
      bool busy = false,
      bool stale = false,
    }) => HostOfferState(
      stage: stage,
      error: failed ? Exception('offline') : null,
      busy: busy,
      stale: stale,
    ).nothingToSend;

    expect(nothing(), isTrue);
    expect(nothing(failed: true), isTrue);
    expect(nothing(stage: HostOfferStage.loading, failed: true), isTrue);
    expect(nothing(stage: HostOfferStage.loading), isFalse);
    expect(nothing(busy: true), isFalse);
    expect(nothing(stale: true), isFalse);
  });
}
