import 'package:catch_payments/domain/payment.dart';
import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_profiles/domain/user_profile.dart';

/// Where the You tab stands.
enum YouStatus { loading, error, unavailable, content }

/// The places the You tab's rows open.
enum YouDestination {
  edit,
  plans,
  activity,
  forms,
  memberships,
  reviews,
  payments,
  settings,
  hostApp,
}

/// What the You tab shows: who the guest is, and a line of news on each place
/// it links to. A count stays null until its listener has data, so its row
/// keeps a quiet subtitle rather than a wrong zero.
class YouState {
  const YouState({
    required this.status,
    this.user,
    this.age,
    this.error,
    this.upcomingCount,
    this.savedCount,
    this.activeMembershipCount,
    this.lastPayment,
    this.paymentsLoaded = false,
    this.quality,
  });

  const YouState.loading() : this(status: YouStatus.loading);

  final YouStatus status;
  final UserProfile? user;

  /// The guest's age today; null until the birthday is set.
  final int? age;
  final Object? error;
  final int? upcomingCount;

  /// Saved events, told on the Plans row: Your plans lists them with an
  /// "All saved" link, so they have no row of their own here.
  final int? savedCount;

  /// Current memberships with organizers.
  final int? activeMembershipCount;

  /// The most recent payment that went through, or null.
  final Payment? lastPayment;

  /// Whether the payments listener has answered, so "No payments yet" is
  /// true rather than a guess.
  final bool paymentsLoaded;

  /// How complete the profile is, with the next things to add; null until
  /// the profile loads.
  final ProfileQualitySummary? quality;
}

/// The most recent completed payment in [payments], or null.
Payment? youLastPayment(Iterable<Payment> payments) {
  Payment? latest;
  for (final payment in payments) {
    if (payment.status != PaymentStatus.completed) continue;
    if (latest == null || payment.createdAt.isAfter(latest.createdAt)) {
      latest = payment;
    }
  }
  return latest;
}
