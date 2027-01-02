import 'package:catch_payments/domain/host_membership_sales.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show GetHostMembershipSalesCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_membership_sales_repository.g.dart';

const _callable = 'getHostMembershipSales';

/// What an organizer's members paid, through the owner-only
/// `getHostMembershipSales` callable: the charges name members, so the app
/// never reads them.
class HostMembershipSalesRepository {
  const HostMembershipSalesRepository({required this._functions});

  final FirebaseFunctions _functions;

  /// The month's totals, one per currency; empty when no member paid.
  Future<List<HostMembershipSales>> month({
    required String organizerId,
    required HostSalesMonth month,
  }) => _read(
    organizerId,
    month,
    (data) => hostMembershipSalesFromCallableData(
      data,
      organizerId: organizerId,
      month: month,
    ),
  );

  /// The month's sales, kept apart per currency; null from a server that
  /// doesn't add them up, or for a month with too many.
  Future<HostSalesSummary?> sales({
    required String organizerId,
    required HostSalesMonth month,
  }) => _read(
    organizerId,
    month,
    (data) =>
        hostSalesFromCallableData(data, organizerId: organizerId, month: month),
  );

  Future<T> _read<T>(
    String organizerId,
    HostSalesMonth month,
    T Function(Object? data) parse,
  ) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(_callable)
          .call<Object?>(
            GetHostMembershipSalesCallableRequest(
              organizerId: organizerId,
              month: month.key,
            ).toJson(),
          );
      return parse(result.data);
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'add up membership payments',
      resource: _callable,
    ),
    mapper: mapMissingCallableAsUnavailable,
  );
}

final _currency = RegExp(r'^[A-Z]{3}$');

/// Parses the callable's answer, rejecting any shape the response contract
/// does not allow and any answer about another organizer or month.
List<HostMembershipSales> hostMembershipSalesFromCallableData(
  Object? data, {
  required String organizerId,
  required HostSalesMonth month,
}) {
  if (data case {
    'organizerId': final String answeredFor,
    'month': final String answeredMonth,
    'totals': final List<Object?> totals,
  } when answeredFor == organizerId && answeredMonth == month.key) {
    return List.unmodifiable([
      for (final total in totals)
        switch (total) {
          {
            'currency': final String currency,
            'chargeCount': final int chargeCount,
            'paidMinor': final int paidMinor,
            'receivedMinor': final int receivedMinor,
          }
              when _currency.hasMatch(currency) &&
                  chargeCount > 0 &&
                  paidMinor >= 0 &&
                  receivedMinor >= 0 =>
            HostMembershipSales(
              month: month,
              currency: currency,
              paymentCount: chargeCount,
              paidMinor: paidMinor,
              receivedMinor: receivedMinor,
            ),
          _ => throw const FormatException('Invalid membership total.'),
        },
    ]);
  }
  throw const FormatException('Invalid membership sales response.');
}

/// Parses the sales of the same answer; null when it carries none.
HostSalesSummary? hostSalesFromCallableData(
  Object? data, {
  required String organizerId,
  required HostSalesMonth month,
}) {
  if (data case {
    'organizerId': final String answeredFor,
    'month': final String answeredMonth,
  } when answeredFor == organizerId && answeredMonth == month.key) {
    return switch (data['sales']) {
      null => null,
      final List<Object?> totals => HostSalesSummary.ofCurrencies(month, [
        for (final total in totals)
          switch (total) {
            {
              'currency': final String currency,
              'paymentCount': final int paymentCount,
              'placeCount': final int placeCount,
              'amountMinor': final int amountMinor,
              'refundedMinor': final int refundedMinor,
              'providerFeeMinor': final int providerFeeMinor,
            }
                when _currency.hasMatch(currency) =>
              HostSalesSummary(
                month: month,
                currency: currency,
                paymentCount: paymentCount,
                placeCount: placeCount,
                amountMinor: amountMinor,
                refundedMinor: refundedMinor,
                providerFeeMinor: providerFeeMinor,
              ),
            _ => throw const FormatException('Invalid sales total.'),
          },
      ]),
      _ => throw const FormatException('Invalid sales totals.'),
    };
  }
  throw const FormatException('Invalid sales response.');
}

@riverpod
HostMembershipSalesRepository hostMembershipSalesRepository(Ref ref) =>
    HostMembershipSalesRepository(
      functions: ref.watch(firebaseFunctionsProvider),
    );

/// One month's membership payments, read when the month is shown.
@riverpod
Future<List<HostMembershipSales>> hostMembershipSales(
  Ref ref, {
  required String organizerId,
  required HostSalesMonth month,
}) => ref
    .watch(hostMembershipSalesRepositoryProvider)
    .month(organizerId: organizerId, month: month);
