import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/organizer/memberships/host_memberships_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/organizer/organizer_fixtures.dart';

void main() {
  /// Every read answers, so a test sees which ones the tab asked for.
  (ProviderContainer, List<String>) container({OrganizerAccess? access}) {
    final reads = <String>[];
    Never offline() => throw StateError('offline');
    final container = ProviderContainer(
      overrides: [
        authenticatedSessionProvider.overrideWithValue(const AsyncLoading()),
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
        watchOrganizerAccessProvider('lantern-lane').overrideWithValue(
          access == null ? const AsyncLoading() : AsyncData(access),
        ),
        hostOrganizerBillsProvider.overrideWith((ref, organizerId) {
          reads.add('bills');
          return Stream.value([organizerBill()]);
        }),
        hostOrganizerBillingStatusProvider.overrideWith((ref, _) {
          reads.add('trial');
          return offline();
        }),
        hostFormPaymentControllerProvider.overrideWith2((_) {
          reads.add('payments');
          return offline();
        }),
        hostMembershipsControllerProvider.overrideWith2((_) {
          reads.add('memberships');
          return offline();
        }),
        hostMessagingSetupProvider.overrideWith((ref, _) {
          reads.add('whatsapp');
          return offline();
        }),
        agentConnectionsProvider.overrideWith((ref, _) {
          reads.add('agents');
          return offline();
        }),
      ],
    );
    addTearDown(container.dispose);
    return (container, reads);
  }

  OrganizerState read(ProviderContainer ref, String uid) {
    final request = OrganizerTabRequest(organizer: lanternLane(), uid: uid);
    final sub = ref.listen(organizerTabControllerProvider(request), (_, _) {});
    addTearDown(sub.close);
    return ref.read(organizerTabControllerProvider(request));
  }

  test('an owner gets the newest bill and the team; the numbers wait for the '
      'session', () async {
    final (ref, _) = container();
    read(ref, organizerOwnerUid);
    await ref.read(hostOrganizerBillsProvider('lantern-lane').future);

    final state = read(ref, organizerOwnerUid);
    expect(state.isOwner, isTrue);
    expect(state.can, OrganizerPermission.everything);
    expect(state.bill?.billId, 'bill-oct');
    expect(state.teamCount, 2);
    expect(state.numbers, OrganizerNumbers.loading);
    expect(state.stats, isEmpty);
    expect(state.hasLink, isFalse);
  });

  test('a host never reads the bill, and reads no money they can’t change', () {
    final (ref, reads) = container(
      access: const OrganizerAccess(
        hosts: {
          organizerHostUid: ['door'],
        },
      ),
    );
    final state = read(ref, organizerHostUid);

    expect(state.isOwner, isFalse);
    expect(state.can, {OrganizerPermission.door});
    expect(state.ownerName, 'Meher');
    expect(state.numbers, OrganizerNumbers.hidden);
    for (final private in ['bills', 'trial', 'payments', 'memberships']) {
      expect(reads, isNot(contains(private)));
    }
  });

  test('until a host’s permissions are read nothing is claimed', () {
    final (ref, _) = container();
    final state = read(ref, organizerHostUid);
    expect(state.accessPending, isTrue);
    expect(state.can, isEmpty);
  });

  test('permissions that cannot be read are failed, not nothing, and read '
      'again', () async {
    var reads = 0;
    final ref = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        watchOrganizerAccessProvider('lantern-lane').overrideWith((ref) {
          reads++;
          return Stream.error(StateError('offline'));
        }),
      ],
    );
    addTearDown(ref.dispose);
    final provider = organizerMemberProvider(
      OrganizerTabRequest(organizer: lanternLane(), uid: organizerHostUid),
    );
    ref.listen(provider, (_, _) {});
    await expectLater(
      ref.read(watchOrganizerAccessProvider('lantern-lane').future),
      throwsStateError,
    );

    final member = ref.read(provider);
    expect(member.pending, isFalse);
    expect(member.can, OrganizerPermission.beforePermissions);
    member.failedAccess!.onRetry();
    ref.read(provider);
    expect(reads, 2);
  });

  test('the stat kinds stay in board order', () {
    expect(OrganizerStatKind.values, [
      OrganizerStatKind.bookings,
      OrganizerStatKind.ticketSales,
      OrganizerStatKind.pageVisits,
      OrganizerStatKind.followers,
    ]);
  });
}
