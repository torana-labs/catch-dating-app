import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_checkout.dart';
import 'package:catch_ui/catch_ui.dart';

/// One step of a prepaid renewal: open the provider's page for the next
/// period, ask the server whether it was paid, or open the page again.
enum MembershipRenewalStep { start, check, reopen }

/// A prepaid renewal the member started: its checkout once the payment page
/// opened, and the step on its way, if any.
typedef MembershipRenewal = ({
  String membershipId,
  HostMembershipCheckout? checkout,
  MembershipRenewalStep? pending,
});

/// One membership with the savings its member-priced bookings produced.
class MyMembershipRow {
  const MyMembershipRow({required this.membership, required this.savedInPaise});

  final HostMembership membership;
  final int savedInPaise;
}

/// What memberships in one currency saved, in its minor units.
typedef MyMembershipsSavedTotal = ({String currency, int amountInPaise});

/// Provider-free display state for Your memberships.
class MyMembershipsState {
  const MyMembershipsState({required this.rows, required this.savedTotals});

  factory MyMembershipsState.from({required List<HostMembership> memberships}) {
    final rows =
        memberships
            .map(
              (membership) => MyMembershipRow(
                membership: membership,
                savedInPaise: membership.savedInPaise,
              ),
            )
            .toList()
          ..sort((a, b) {
            final current =
                (b.membership.isCurrent ? 1 : 0) -
                (a.membership.isCurrent ? 1 : 0);
            return current != 0
                ? current
                : a.membership.planName.compareTo(b.membership.planName);
          });
    final totals = <String, int>{};
    for (final membership in memberships) {
      totals.update(
        membership.currency,
        (total) => total + membership.savedInPaise,
        ifAbsent: () => membership.savedInPaise,
      );
    }
    return MyMembershipsState(
      rows: List.unmodifiable(rows),
      savedTotals: List.unmodifiable([
        for (final MapEntry(key: currency, value: amount) in totals.entries)
          (currency: currency, amountInPaise: amount),
      ]),
    );
  }

  /// The usual shape with stand-in words, for the page while it loads.
  static final sample = MyMembershipsState.from(
    memberships: [
      HostMembership(
        id: '',
        organizerId: '',
        uid: '',
        planId: '',
        planName: CatchSkeleton.sampleRecordTitle,
        interval: HostMembershipInterval.monthly,
        status: HostMembershipStatus.active,
        priceInPaise: 100000,
        currency: 'INR',
        currentPeriodEnd: DateTime(2030),
        trialEndsAt: null,
        cancelAtPeriodEnd: false,
        pauseInitiator: null,
        memberSince: DateTime(2026),
        accumulatedTenure: Duration.zero,
        tenureStretchStartedAt: null,
        savedInPaise: 100000,
      ),
    ],
  );

  final List<MyMembershipRow> rows;

  /// What the memberships saved, one total per currency in first-seen
  /// order: amounts in different currencies never add up.
  final List<MyMembershipsSavedTotal> savedTotals;

  bool get isEmpty => rows.isEmpty;
}
