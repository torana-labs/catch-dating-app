import 'package:catch_bookings/domain/event_viewer_state.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_detail_screen_state.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_event_facts.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/host_membership_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

EventHostMembershipFacts _facts({
  bool member = false,
  bool applied = false,
  bool capReached = false,
  int savings = 0,
  bool membersOnly = false,
  DateTime? opensAt,
  HostMembershipEventOffer? offer,
}) => EventHostMembershipFacts(
  memberPlanName: member ? 'Sunday Runners' : null,
  memberStatus: member ? HostMembershipStatus.active : null,
  entitled: member,
  listPriceInPaise: 50000,
  memberPriceApplied: applied,
  bookingCapReached: capReached,
  savingsInPaise: savings,
  membersOnly: membersOnly,
  generalSaleOpensAt: opensAt,
  offer: offer,
);

HostMembershipEventOffer _offer({bool unlocksAccess = false}) =>
    HostMembershipEventOffer(
      planId: testPlanId,
      planName: 'Sunday Runners',
      interval: HostMembershipInterval.monthly,
      planPriceInPaise: 49900,
      memberPriceInPaise: 0,
      savingsInPaise: 50000,
      unlocksAccess: unlocksAccess,
    );

EventViewerState _viewer(
  EventHostMembershipFacts facts, {
  String? reason,
  int price = 50000,
}) => viewerFixture(reason: reason, price: price, hostMembership: facts);

void main() {
  final now = DateTime(2026, 10, 2, 12);
  final event = buildEvent(
    startTime: now.add(const Duration(days: 3)),
    priceInPaise: 50000,
  );
  final user = buildUser();
  final l10n = AppLocalizationsEn();

  EventDetailBookingDockState dock(EventViewerState viewer) =>
      eventDetailBookingDockStateFrom(
        l10n: l10n,
        event: event,
        userProfile: user,
        participation: null,
        currentViewer: viewer,
        now: now,
        hasInviteCode: false,
        supportsPaidBookings: true,
      );

  test('an included member books free with an included note', () {
    final state = dock(
      _viewer(_facts(member: true, applied: true, savings: 50000), price: 0),
    );
    expect(state.primaryAction, EventDetailBookingDockAction.book);
    expect(state.price, 'Free');
    expect(
      state.membershipNote,
      'Included with your Sunday Runners membership',
    );
    expect(state.membershipOffer, isNull);
  });

  test('a discounted member sees the usual price beside the member price', () {
    final state = dock(
      _viewer(
        _facts(member: true, applied: true, savings: 10000),
        price: 40000,
      ),
    );
    expect(state.leadingKind, EventDetailBookingDockLeadingKind.price);
    expect(state.priceNote, contains('Member price'));
    expect(state.membershipNote, contains('save'));
  });

  test('non-members get the upsell offer', () {
    final state = dock(_viewer(_facts(offer: _offer())));
    expect(state.membershipOffer?.planName, 'Sunday Runners');
    expect(state.membershipOffer?.makesEventFree, isTrue);
  });

  test('members-only and early access restrictions explain themselves', () {
    final membersOnly = dock(
      _viewer(
        _facts(membersOnly: true, offer: _offer(unlocksAccess: true)),
        reason: 'paidMembershipRequired',
      ),
    );
    expect(membersOnly.label, 'Members only');
    expect(membersOnly.primaryAction, EventDetailBookingDockAction.none);
    expect(membersOnly.membershipOffer?.unlocksAccess, isTrue);

    final opens = now.add(const Duration(days: 1));
    final early = dock(
      _viewer(_facts(opensAt: opens), reason: 'memberEarlyAccess'),
    );
    expect(early.label, startsWith('Members only until'));
    expect(early.primaryAction, EventDetailBookingDockAction.none);
  });

  test('the booking cap falls back to list price with a note', () {
    final state = dock(_viewer(_facts(member: true, capReached: true)));
    expect(state.membershipNote, contains('upcoming booking limit'));
  });
}
