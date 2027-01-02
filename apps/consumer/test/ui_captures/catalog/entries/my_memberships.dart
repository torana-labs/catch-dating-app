// Review captures for Your memberships: loading, not loaded, none, signed out,
// every kind of membership, and a pause on its way or refused. Synthetic names
// only.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/memberships/my_memberships_screen.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_test/flutter_test.dart';

final myMembershipsCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'my_memberships',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _overrides(() => Stream.value(_memberships)),
    builder: (context) => const MyMembershipsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'my_memberships_loading',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      () => Completer<List<HostMembership>>().future.asStream(),
    ),
    builder: (context) => const MyMembershipsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'my_memberships_error',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      () => Stream.error(StateError('memberships failed')),
    ),
    builder: (context) => const MyMembershipsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'my_memberships_empty',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(() => Stream.value(const [])),
    builder: (context) => const MyMembershipsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'my_memberships_signed_out',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData<String?>(null)),
    ],
    builder: (context) => const MyMembershipsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'my_memberships_pause_pending',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      () => Stream.value([_memberships.first]),
      change: () => Completer<void>().future,
    ),
    builder: (context) => const MyMembershipsScreen(),
    drive: _pause,
  ),
  ScreenCaptureEntry(
    id: 'my_memberships_pause_error',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      () => Stream.value([_memberships.first]),
      change: () async => throw StateError('pause refused'),
    ),
    builder: (context) => const MyMembershipsScreen(),
    drive: _pause,
  ),
];

/// Presses Pause and agrees to it.
Future<void> _pause(WidgetTester tester) async {
  final pause = find.byKey(
    const ValueKey('host-membership-pause-membership-active'),
  );
  await tester.ensureVisible(pause);
  await pumpFeatureUi(tester);
  await tester.tap(pause);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
  // Only the dialog's own button is in reach; the page's is behind it.
  await tester.tap(find.text('Pause membership').hitTestable());
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
}

List<Object> _overrides(
  Stream<List<HostMembership>> Function() read, {
  Future<void> Function()? change,
}) => <Object>[
  uidProvider.overrideWithValue(const AsyncData<String?>('guest')),
  watchMyHostMembershipsProvider('guest').overrideWith((ref) => read()),
  hostMembershipRepositoryProvider.overrideWithValue(_Memberships(change)),
];

class _Memberships extends Fake implements HostMembershipRepository {
  _Memberships(this._change);

  final Future<void> Function()? _change;

  @override
  Future<void> manageMembership({
    required String membershipId,
    required HostMembershipAction action,
  }) => _change!();
}

final _memberships = [
  _membership(
    id: 'membership-active',
    planName: 'Sunday Runners',
    savedInPaise: 50000,
  ),
  _membership(
    id: 'membership-paused',
    planName: 'Lantern Lane Quiz Club',
    periodEnd: DateTime(2026, 12, 6),
    status: HostMembershipStatus.paused,
    pausedBy: HostMembershipPauseInitiator.member,
  ),
  _membership(
    id: 'membership-prepaid',
    planName: 'Harbour Coffee Mornings',
    periodEnd: DateTime(2026, 11, 29),
    billing: HostMembershipBilling.prepaid,
    atPeriodEnd: HostMembershipPrepaidAtPeriodEnd.remind,
  ),
  _membership(
    id: 'membership-past-due',
    planName: 'Courtside Evenings',
    periodEnd: DateTime(2026, 11, 25),
    status: HostMembershipStatus.pastDue,
  ),
];

/// The tenure stands still, so a picture does not change from day to day.
HostMembership _membership({
  required String id,
  required String planName,
  HostMembershipStatus status = HostMembershipStatus.active,
  HostMembershipPauseInitiator? pausedBy,
  HostMembershipBilling billing = HostMembershipBilling.subscription,
  HostMembershipPrepaidAtPeriodEnd? atPeriodEnd,
  int savedInPaise = 0,
  DateTime? periodEnd,
}) => HostMembership(
  id: id,
  organizerId: 'organizer-1',
  uid: 'guest',
  planId: 'plan-1',
  planName: planName,
  interval: HostMembershipInterval.monthly,
  status: status,
  priceInPaise: 49900,
  currency: 'INR',
  currentPeriodEnd: periodEnd ?? DateTime(2026, 11, 22),
  trialEndsAt: null,
  cancelAtPeriodEnd: false,
  pauseInitiator: pausedBy,
  memberSince: DateTime(2026, 9, 18),
  accumulatedTenure: const Duration(days: 35),
  tenureStretchStartedAt: null,
  savedInPaise: savedInPaise,
  memberPricedBookings: savedInPaise == 0 ? 0 : 2,
  billing: billing,
  prepaidAtPeriodEnd: atPeriodEnd,
);
