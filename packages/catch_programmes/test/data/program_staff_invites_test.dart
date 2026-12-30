import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_programmes/data/program_access_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 20, 10);
  const phone = '+919900001111';

  Map<String, Object?> row({
    String number = phone,
    String status = 'pending',
    Duration left = const Duration(days: 3),
    String? title = 'Wedding weekend',
  }) => {
    'programId': 'p1',
    'organizerId': 'o1',
    'programTitle': ?title,
    'organizerName': 'Lakeside Weddings',
    'phoneE164': number,
    'displayName': 'Priya',
    'duties': [
      {
        'duty': 'hotelDesk',
        'pickupPointIds': <String>[],
        'hotelIds': <String>[],
      },
    ],
    'status': status,
    'expiresAt': Timestamp.fromDate(now.add(left)),
  };

  Future<ProgramStaffInvitesRepository> seeded(
    Map<String, Map<String, Object?>> rows,
  ) async {
    final firestore = FakeFirebaseFirestore();
    for (final MapEntry(:key, :value) in rows.entries) {
      await firestore.collection('programStaffInvites').doc(key).set(value);
    }
    final clock = AppClock.custom(() => now);
    return ProgramStaffInvitesRepository(
      firestore,
      ProgramAccessRepository(firestore, clock),
      clock,
    );
  }

  test('a person finds only their own invites that still work', () async {
    final invites = await seeded({
      'later': row(),
      'soon': row(left: const Duration(hours: 2), title: null),
      'gone': row(left: const Duration(hours: -1)),
      'used': row(status: 'claimed'),
      'other': row(number: '+919900002222'),
    });
    final mine = await invites.watchForPhone(phone).first;
    expect(mine.map((invite) => invite.id), ['soon', 'later']);
    final [older, invite] = mine;
    expect(older.programTitle, isNull);
    expect(invite.programTitle, 'Wedding weekend');
    expect(invite.organizerName, 'Lakeside Weddings');
    expect(invite.name, 'Priya');
    expect(invite.duties, [ProgramStaffDuty.hotelDesk]);
  });

  test('an invite stops counting the moment it runs out', () {
    final invite = ProgramStaffInvite.fromMap('i', row(), expiresAt: now);
    expect(liveProgramStaffInvites([invite], now), isEmpty);
    expect(
      liveProgramStaffInvites([
        invite,
      ], now.subtract(const Duration(seconds: 1))),
      [invite],
    );
  });
}
