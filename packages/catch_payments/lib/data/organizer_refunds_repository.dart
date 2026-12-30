import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show ManageOrganizerRefundsCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_refunds_repository.g.dart';

const _callable = 'manageOrganizerRefunds';

@riverpod
OrganizerRefundsRepository organizerRefundsRepository(Ref ref) =>
    OrganizerRefundsRepository(functions: ref.watch(firebaseFunctionsProvider));

/// Lists and confirms the refunds an organizer makes by hand, through the
/// `manageOrganizerRefunds` callable (#2718). Whoever sees sales may list
/// them; only the owner may confirm one. Every call returns the refunds still
/// to make, oldest due first.
class OrganizerRefundsRepository {
  const OrganizerRefundsRepository({required this._functions});

  final FirebaseFunctions _functions;

  Future<List<OrganizerRefund>> list({required String organizerId}) async =>
      (await _call(
        ManageOrganizerRefundsCallableRequest(
          organizerId: organizerId,
          action: OrganizerRefundAction.list.name,
          source: null,
          paymentId: null,
        ),
      )).refunds;

  /// Records that the organizer refunded [refund]'s guest outside the
  /// provider, then returns the refunds still to make. Throws
  /// [OrganizerRefundNotPendingException] when the payment is no longer
  /// waiting for a refund made by hand.
  Future<List<OrganizerRefund>> confirm({
    required String organizerId,
    required OrganizerRefund refund,
  }) async {
    try {
      return (await _call(
        ManageOrganizerRefundsCallableRequest(
          organizerId: organizerId,
          action: OrganizerRefundAction.confirm.name,
          source: refund.source.name,
          paymentId: refund.paymentId,
        ),
      )).refunds;
    } catch (error) {
      if (backendCallableErrorIdentity(error)?.code == 'failed-precondition') {
        throw OrganizerRefundNotPendingException(refund.paymentId);
      }
      rethrow;
    }
  }

  Future<OrganizerRefundsResponse> _call(
    ManageOrganizerRefundsCallableRequest request,
  ) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(_callable)
          .call<Object?>(request.toJson());
      return organizerRefundsFromCallableData(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: '${request.action} organizer refunds',
      resource: _callable,
    ),
    mapper: mapMissingCallableAsUnavailable,
  );
}

/// The refunds callable's answer: the refunds still to make and, after a
/// confirm, the confirmed payment's status.
typedef OrganizerRefundsResponse = ({
  List<OrganizerRefund> refunds,
  String? confirmedStatus,
});

final _paymentId = RegExp(r'^(pp|ep|fp)_[a-f0-9]{32}$');
final _currency = RegExp(r'^[A-Z]{3}$');

/// Parses `{refunds: [...], confirmedStatus}` from `manageOrganizerRefunds`,
/// rejecting any shape the response contract does not allow.
OrganizerRefundsResponse organizerRefundsFromCallableData(Object? data) {
  if (data case {
    'refunds': final List<Object?> refunds,
    'confirmedStatus': final String? confirmedStatus,
  } when confirmedStatus == null || confirmedStatus.isNotEmpty) {
    return (
      refunds: [
        for (final item in refunds)
          switch (item) {
            final Map<Object?, Object?> refund &&
                    {
                      'source': final String source,
                      'paymentId': final String paymentId,
                      'amountMinor': final int amountMinor,
                      'currency': final String currency,
                      'dueSinceMillis': final int dueSinceMillis,
                    }
                when _paymentId.hasMatch(paymentId) &&
                    amountMinor > 0 &&
                    _currency.hasMatch(currency) &&
                    dueSinceMillis >= 0 =>
              OrganizerRefund(
                source: _source(source),
                paymentId: paymentId,
                amountMinor: amountMinor,
                currency: currency,
                dueSince: DateTime.fromMillisecondsSinceEpoch(
                  dueSinceMillis,
                  isUtc: true,
                ),
                guestName: _name(refund['guestName']),
                itemName: _name(refund['itemName']),
              ),
            _ => throw const FormatException('Invalid organizer refund.'),
          },
      ],
      confirmedStatus: confirmedStatus,
    );
  }
  throw const FormatException('Invalid organizer refunds response.');
}

/// A name the server may leave out or send as null.
String? _name(Object? value) => switch (value) {
  null => null,
  final String name when name.isNotEmpty => name,
  _ => throw const FormatException('Invalid organizer refund name.'),
};

OrganizerRefundSource _source(String name) =>
    OrganizerRefundSource.values
        .where((value) => value.name == name)
        .firstOrNull ??
    (throw FormatException('Unknown organizer refund source: $name'));
