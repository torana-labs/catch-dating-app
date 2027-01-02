import 'package:catch_kernel/country_markets.dart';
import 'package:meta/meta.dart';

/// Which checkout a sale came through: a website ticket, an event offer or a
/// form fee.
enum HostSalePurpose {
  publicEvent,
  offer,
  form;

  static HostSalePurpose fromWire(Object? value) => switch (value) {
    'publicEvent' => publicEvent,
    'offer' => offer,
    'form' => form,
    _ => throw FormatException('Unknown sale purpose: $value'),
  };
}

/// Where a sale's refunds stand.
enum HostSaleStatus {
  paid,
  partRefunded,
  refunded;

  static HostSaleStatus fromWire(Object? value) => switch (value) {
    'paid' => paid,
    'partRefunded' => partRefunded,
    'refunded' => refunded,
    _ => throw FormatException('Unknown sale status: $value'),
  };
}

/// Which sales the list shows.
enum HostSalesFilter { all, refunds }

/// One India-time calendar month, as the server keys sales (`YYYY-MM`).
@immutable
class HostSalesMonth implements Comparable<HostSalesMonth> {
  const HostSalesMonth(this.year, this.month)
    : assert(month >= 1 && month <= 12);

  /// The India-time month [instant] falls in.
  factory HostSalesMonth.of(DateTime instant) {
    final india = instant.toUtc().add(_indiaOffset);
    return HostSalesMonth(india.year, india.month);
  }

  static const _indiaOffset = Duration(hours: 5, minutes: 30);

  final int year;
  final int month;

  /// The server's key, such as `2026-12`.
  String get key => '$year-${month.toString().padLeft(2, '0')}';

  HostSalesMonth get previous => month == 1
      ? HostSalesMonth(year - 1, 12)
      : HostSalesMonth(year, month - 1);

  HostSalesMonth get next => month == 12
      ? HostSalesMonth(year + 1, 1)
      : HostSalesMonth(year, month + 1);

  /// The month and the [count] - 1 months before it, oldest first.
  List<HostSalesMonth> trailing(int count) {
    final months = <HostSalesMonth>[this];
    while (months.length < count) {
      months.insert(0, months.first.previous);
    }
    return months;
  }

  /// The first day, for formatting the month's name.
  DateTime get firstDay => DateTime(year, month);

  @override
  int compareTo(HostSalesMonth other) => year != other.year
      ? year.compareTo(other.year)
      : month.compareTo(other.month);

  @override
  bool operator ==(Object other) =>
      other is HostSalesMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => key;
}

/// One captured guest payment into the organizer's own provider account, as
/// `hostSaleViews` carries it. Amounts are in minor units.
@immutable
class HostSale {
  const HostSale({
    required this.paymentId,
    required this.purpose,
    required this.capturedAt,
    required this.currency,
    required this.amountMinor,
    required this.refundedMinor,
    required this.providerFeeMinor,
    required this.netMinor,
    required this.placeCount,
    required this.status,
    required this.eventId,
    required this.itemName,
    required this.guestName,
    required this.providerPaymentId,
    this.refundPendingMinor = 0,
  });

  /// The view as the server writes it; throws on any other shape.
  factory HostSale.fromView(
    String organizerId,
    String paymentId,
    Map<String, Object?> data,
  ) {
    if (data['version'] != 1 ||
        data['organizerId'] != organizerId ||
        data['paymentId'] != paymentId) {
      throw const FormatException('Sale view changed identity');
    }
    int whole(String field) => switch (data[field]) {
      final int value => value,
      _ => throw FormatException('Sale view has no $field'),
    };
    String? text(String field) => switch (data[field]) {
      final String value when value.isNotEmpty => value,
      _ => null,
    };
    return HostSale(
      paymentId: paymentId,
      purpose: HostSalePurpose.fromWire(data['purpose']),
      capturedAt: DateTime.fromMillisecondsSinceEpoch(
        whole('capturedAtMillis'),
      ),
      // A view without one reads the market catalog's default.
      currency: text('currency') ?? defaultCurrencyCode,
      amountMinor: whole('amountMinor'),
      refundedMinor: whole('refundedMinor'),
      providerFeeMinor: whole('providerFeeMinor'),
      netMinor: whole('netMinor'),
      placeCount: whole('placeCount'),
      status: HostSaleStatus.fromWire(data['status']),
      eventId: text('eventId'),
      itemName: text('itemName'),
      guestName: text('guestName'),
      providerPaymentId: text('providerPaymentId'),
      // Absent from servers that don't send it and when nothing is owed.
      refundPendingMinor: switch (data['refundPendingMinor']) {
        final int value when value > 0 => value,
        _ => 0,
      },
    );
  }

  final String paymentId;
  final HostSalePurpose purpose;
  final DateTime capturedAt;
  final String currency;
  final int amountMinor;
  final int refundedMinor;

  /// The payment provider's whole fee, including its GST.
  final int providerFeeMinor;

  /// What reaches the organizer's provider account.
  final int netMinor;

  /// Tickets (places) bought; 1 for offers and form fees.
  final int placeCount;
  final HostSaleStatus status;
  final String? eventId;

  /// The event name, or the form fee's description.
  final String? itemName;

  /// The name the guest gave this organizer; null when there is none.
  final String? guestName;

  /// The provider's payment id, as the organizer's own dashboard shows it.
  final String? providerPaymentId;

  /// Owed back to the guest and not returned yet; not in [refundedMinor].
  final int refundPendingMinor;

  @override
  bool operator ==(Object other) =>
      other is HostSale &&
      other.paymentId == paymentId &&
      other.purpose == purpose &&
      other.capturedAt == capturedAt &&
      other.currency == currency &&
      other.amountMinor == amountMinor &&
      other.refundedMinor == refundedMinor &&
      other.providerFeeMinor == providerFeeMinor &&
      other.netMinor == netMinor &&
      other.placeCount == placeCount &&
      other.status == status &&
      other.eventId == eventId &&
      other.itemName == itemName &&
      other.guestName == guestName &&
      other.providerPaymentId == providerPaymentId &&
      other.refundPendingMinor == refundPendingMinor;

  @override
  int get hashCode => Object.hash(
    paymentId,
    purpose,
    capturedAt,
    currency,
    amountMinor,
    refundedMinor,
    providerFeeMinor,
    netMinor,
    placeCount,
    status,
    eventId,
    itemName,
    guestName,
    providerPaymentId,
    refundPendingMinor,
  );
}

/// One month's sales added up. Amounts are in minor units.
@immutable
class HostSalesSummary {
  const HostSalesSummary({
    required this.month,
    required this.paymentCount,
    required this.placeCount,
    required this.amountMinor,
    required this.refundedMinor,
    required this.providerFeeMinor,
    this.currency,
    this.byCurrency = const [],
  });

  /// The month from its totals in each currency, as the server adds them up.
  factory HostSalesSummary.ofCurrencies(
    HostSalesMonth month,
    List<HostSalesSummary> totals,
  ) => totals.length == 1
      ? totals.single
      : HostSalesSummary(
          month: month,
          paymentCount: totals.fold(
            0,
            (sum, total) => sum + total.paymentCount,
          ),
          placeCount: totals.fold(0, (sum, total) => sum + total.placeCount),
          // Two currencies have no sum; [inCurrency] has the amounts.
          amountMinor: 0,
          refundedMinor: 0,
          providerFeeMinor: 0,
          byCurrency: totals,
        );

  final HostSalesMonth month;
  final int paymentCount;
  final int placeCount;
  final int amountMinor;
  final int refundedMinor;
  final int providerFeeMinor;

  /// What the amounts are in; null when the server didn't say, or when they
  /// are in several currencies.
  final String? currency;

  /// The month's total in each currency when it sold in several.
  final List<HostSalesSummary> byCurrency;

  /// What reached the organizer's provider account.
  int get netMinor => amountMinor - refundedMinor - providerFeeMinor;

  /// The currencies the month is known to have sold in.
  List<String> get currencies => [
    ?currency,
    for (final total in byCurrency) ?total.currency,
  ];

  /// The month's total in one currency; zero when it sold nothing in it. A
  /// total whose currency isn't known stands for every one.
  HostSalesSummary inCurrency(String code) {
    if (currencies.isEmpty || currency == code) return this;
    return byCurrency.where((total) => total.currency == code).firstOrNull ??
        HostSalesSummary(
          month: month,
          paymentCount: 0,
          placeCount: 0,
          amountMinor: 0,
          refundedMinor: 0,
          providerFeeMinor: 0,
          currency: code,
        );
  }

  @override
  bool operator ==(Object other) =>
      other is HostSalesSummary &&
      other.month == month &&
      other.paymentCount == paymentCount &&
      other.placeCount == placeCount &&
      other.amountMinor == amountMinor &&
      other.refundedMinor == refundedMinor &&
      other.providerFeeMinor == providerFeeMinor &&
      other.currency == currency &&
      other.byCurrency.length == byCurrency.length &&
      byCurrency.indexed.every((item) => other.byCurrency[item.$1] == item.$2);

  @override
  int get hashCode => Object.hash(
    month,
    paymentCount,
    placeCount,
    amountMinor,
    refundedMinor,
    providerFeeMinor,
    currency,
    Object.hashAll(byCurrency),
  );
}

/// One page of a month's sales, newest first.
@immutable
class HostSalesPage {
  const HostSalesPage({required this.sales, required this.hasMore});

  final List<HostSale> sales;

  /// More sales than [sales] match; asking for a larger page shows them.
  final bool hasMore;
}
