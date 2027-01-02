import 'package:catch_payments/data/host_membership_sales_repository.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_sales_repository.g.dart';

/// The organizer's own sales from the owner's `hostSaleViews`: one view per
/// captured guest payment into the organizer's provider account, keyed by
/// India-time month. Only the owner, or a host who may see sales,
/// can read them.
class HostSalesRepository {
  const HostSalesRepository(this._firestore);

  static const views = 'hostSaleViews';
  static final _documentId = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,119}$');

  /// Sales one page shows; Show more grows the page by as many again.
  static const pageSize = ReadLimitPolicy.historyPage;

  final FirebaseFirestore _firestore;

  Query<Map<String, Object?>> _month(String organizerId, HostSalesMonth month) {
    if (!_documentId.hasMatch(organizerId)) {
      throw ArgumentError.value(organizerId, 'organizerId');
    }
    return _firestore
        .collection(views)
        .where('organizerId', isEqualTo: organizerId)
        .where('month', isEqualTo: month.key);
  }

  /// The month's newest [limit] sales, live, so a refund made elsewhere
  /// shows at once. One extra row is read to know whether more exist.
  // firestore-index: hostSaleViews(organizerId:ASCENDING, month:ASCENDING, capturedAtMillis:DESCENDING)
  // firestore-index: hostSaleViews(organizerId:ASCENDING, month:ASCENDING, status:ASCENDING, capturedAtMillis:DESCENDING)
  Stream<HostSalesPage> watchPage({
    required String organizerId,
    required HostSalesMonth month,
    required HostSalesFilter filter,
    required int limit,
  }) {
    var query = _month(organizerId, month);
    if (filter == HostSalesFilter.refunds) {
      query = query.where(
        'status',
        whereIn: [
          HostSaleStatus.partRefunded.name,
          HostSaleStatus.refunded.name,
        ],
      );
    }
    return withBackendErrorStream(
      () => query
          .orderBy('capturedAtMillis', descending: true)
          .limit(limit + 1)
          .snapshots()
          .map((snapshot) {
            final sales = [
              for (final doc in snapshot.docs.take(limit))
                HostSale.fromView(organizerId, doc.id, doc.data()),
            ];
            return HostSalesPage(
              sales: sales,
              hasMore: snapshot.docs.length > limit,
            );
          }),
      context: const BackendErrorContext(
        service: BackendService.firestore,
        action: 'watch organizer sales',
        resource: views,
      ),
    );
  }

  /// Whether the organizer has sold anything, in any month.
  Future<bool> hasSales(String organizerId) async {
    if (!_documentId.hasMatch(organizerId)) {
      throw ArgumentError.value(organizerId, 'organizerId');
    }
    final snapshot = await withBackendErrorContext(
      () => _firestore
          .collection(views)
          .where('organizerId', isEqualTo: organizerId)
          .limit(ReadLimitPolicy.lookup)
          .get(),
      context: const BackendErrorContext(
        service: BackendService.firestore,
        action: 'check for organizer sales',
        resource: views,
      ),
    );
    return snapshot.docs.isNotEmpty;
  }

  /// The month added up with one Firestore aggregate query (a count and four
  /// sums), so a busy month costs a read per thousand sales, not one each.
  Future<HostSalesSummary> summary({
    required String organizerId,
    required HostSalesMonth month,
  }) async {
    final snapshot = await withBackendErrorContext(
      () => _month(organizerId, month)
          .aggregate(
            count(),
            sum('placeCount'),
            sum('amountMinor'),
            sum('refundedMinor'),
            sum('providerFeeMinor'),
          )
          .get(),
      context: const BackendErrorContext(
        service: BackendService.firestore,
        action: 'add up organizer sales',
        resource: views,
      ),
    );
    int total(String field) => (snapshot.getSum(field) ?? 0).round();
    return HostSalesSummary(
      month: month,
      paymentCount: snapshot.count ?? 0,
      placeCount: total('placeCount'),
      amountMinor: total('amountMinor'),
      refundedMinor: total('refundedMinor'),
      providerFeeMinor: total('providerFeeMinor'),
    );
  }
}

@riverpod
HostSalesRepository hostSalesRepository(Ref ref) =>
    HostSalesRepository(ref.watch(firebaseFirestoreProvider));

/// A month's sales listener, newest first. It is a Firestore listener: it
/// declares no cache lifetime, and refunds arrive on their own.
@riverpod
Stream<HostSalesPage> hostSalesPage(
  Ref ref, {
  required String organizerId,
  required HostSalesMonth month,
  required HostSalesFilter filter,
  required int limit,
}) => ref
    .watch(hostSalesRepositoryProvider)
    .watchPage(
      organizerId: organizerId,
      month: month,
      filter: filter,
      limit: limit,
    );

/// Whether the organizer has sold anything yet, for Sales before the first
/// paid booking.
@riverpod
Future<bool> hostHasSales(Ref ref, String organizerId) =>
    ref.watch(hostSalesRepositoryProvider).hasSales(organizerId);

/// One month's totals, kept apart per currency when the server can; else
/// added up from the sales themselves. The screen refetches it when that month's sales
/// listener changes.
@riverpod
Future<HostSalesSummary> hostSalesSummary(
  Ref ref, {
  required String organizerId,
  required HostSalesMonth month,
}) async {
  final sales = ref.watch(hostSalesRepositoryProvider);
  final server = ref.watch(hostMembershipSalesRepositoryProvider);
  HostSalesSummary? apart;
  try {
    apart = await server.sales(organizerId: organizerId, month: month);
  } on Object {
    // Membership money that can't be added up must not hide the sales.
    apart = null;
  }
  return apart ?? await sales.summary(organizerId: organizerId, month: month);
}
