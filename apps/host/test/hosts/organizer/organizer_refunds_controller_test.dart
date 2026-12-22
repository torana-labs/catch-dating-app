import 'dart:async';

import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_payments/data/organizer_refunds_repository.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _ticket = OrganizerRefund(
  source: OrganizerRefundSource.publicEvent,
  paymentId: 'pp_${'1' * 32}',
  amountMinor: 150000,
  currency: 'NPR',
  dueSince: DateTime.utc(2026, 11, 4),
);

final _form = OrganizerRefund(
  source: OrganizerRefundSource.form,
  paymentId: 'fp_${'2' * 32}',
  amountMinor: 20000,
  currency: 'NPR',
  dueSince: DateTime.utc(2026, 11, 6),
);

class _Repository extends Fake implements OrganizerRefundsRepository {
  final calls = <String>[];
  List<OrganizerRefund> refunds = const [];
  Object? confirmError;
  Object? listError;
  Completer<List<OrganizerRefund>>? pending;

  @override
  Future<List<OrganizerRefund>> list({required String organizerId}) async {
    expect(organizerId, 'org_test');
    calls.add('list');
    if (listError case final failure?) throw failure;
    return refunds;
  }

  @override
  Future<List<OrganizerRefund>> confirm({
    required String organizerId,
    required OrganizerRefund refund,
  }) async {
    expect(organizerId, 'org_test');
    calls.add('confirm ${refund.paymentId}');
    if (pending case final request?) return request.future;
    if (confirmError case final failure?) throw failure;
    return refunds;
  }
}

void main() {
  final provider = organizerRefundsControllerProvider('org_test');

  ProviderContainer setUp(_Repository repository) {
    final container = ProviderContainer(
      overrides: [
        organizerRefundsRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    return container;
  }

  test('reads the refunds, then confirms one and shows the rest', () async {
    final repository = _Repository()..refunds = [_ticket, _form];
    final container = setUp(repository);
    final first = await container.read(provider.future);
    expect(first.refunds, [_ticket, _form]);
    expect(first.confirming, isFalse);

    repository.refunds = [_form];
    await container.read(provider.notifier).confirm(_ticket);

    expect(repository.calls, ['list', 'confirm ${_ticket.paymentId}']);
    final state = container.read(provider).requireValue;
    expect(state.refunds, [_form]);
    expect(state.confirmingPaymentId, isNull);
    expect(state.error, isNull);
  });

  test('a failed confirm keeps the refunds and reports why', () async {
    final repository = _Repository()..refunds = [_ticket];
    final container = setUp(repository);
    await container.read(provider.future);

    repository.confirmError = StateError('offline');
    await container.read(provider.notifier).confirm(_ticket);

    final state = container.read(provider).requireValue;
    expect(state.refunds, [_ticket]);
    expect(state.error, isA<StateError>());
    expect(state.confirming, isFalse);
  });

  test(
    'a refund no longer waiting drops out when the list is read again',
    () async {
      final repository = _Repository()..refunds = [_ticket, _form];
      final container = setUp(repository);
      await container.read(provider.future);

      repository
        ..confirmError = OrganizerRefundNotPendingException(_ticket.paymentId)
        ..refunds = [_form];
      await container.read(provider.notifier).confirm(_ticket);

      expect(repository.calls, [
        'list',
        'confirm ${_ticket.paymentId}',
        'list',
      ]);
      final state = container.read(provider).requireValue;
      expect(state.refunds, [_form]);
      expect(state.error, isNull);
    },
  );

  test('when the list cannot be read again the refund stays, with the '
      'error', () async {
    final repository = _Repository()..refunds = [_ticket];
    final container = setUp(repository);
    await container.read(provider.future);

    repository
      ..confirmError = OrganizerRefundNotPendingException(_ticket.paymentId)
      ..listError = StateError('offline');
    await container.read(provider.notifier).confirm(_ticket);

    final state = container.read(provider).requireValue;
    expect(state.refunds, [_ticket]);
    expect(state.error, isA<OrganizerRefundNotPendingException>());
  });

  test('a running confirm fences the next one', () async {
    final repository = _Repository()..refunds = [_ticket, _form];
    final container = setUp(repository);
    await container.read(provider.future);

    repository.pending = Completer<List<OrganizerRefund>>();
    final first = container.read(provider.notifier).confirm(_ticket);
    expect(
      container.read(provider).requireValue.confirmingPaymentId,
      _ticket.paymentId,
    );
    await container.read(provider.notifier).confirm(_form);
    expect(repository.calls, ['list', 'confirm ${_ticket.paymentId}']);

    repository.pending!.complete([_form]);
    await first;
    final state = container.read(provider).requireValue;
    expect(state.confirming, isFalse);
    expect(state.refunds, [_form]);
  });

  test('a failed first read is the provider error', () async {
    final repository = _Repository()..listError = StateError('offline');
    final container = setUp(repository);
    await expectLater(container.read(provider.future), throwsStateError);
    expect(container.read(provider).hasError, isTrue);
  });
}
