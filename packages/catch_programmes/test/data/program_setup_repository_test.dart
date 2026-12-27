import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('revoke accepts the committed mutation receipt', () async {
    final functions = _Functions()
      ..response = {
        'entityId': 'staff',
        'revision': 8,
        'alreadyApplied': false,
      };
    final receipt = await ProgramSetupRepository(functions).revokeStaff(
      programId: 'program',
      member: ProgramStaffMember(
        uid: 'staff',
        displayName: 'Staff',
        phoneLastFour: '1111',
        duties: const [],
        status: ProgramStaffStatus.active,
        expiresAt: DateTime(2030),
        revision: 7,
      ),
    );
    expect(receipt.entityId, 'staff');
    expect(receipt.revision, 8);
    expect(receipt.alreadyApplied, isFalse);
    expect(functions.calls, ['revokeProgramStaff']);
    expect(functions.payload, {
      'programId': 'program',
      'uid': 'staff',
      'expectedRevision': 7,
    });
  });

  test(
    'updateGuest sends only what changed, and clears what was emptied',
    () async {
      final functions = _Functions()
        ..response = {
          'entityId': 'guest',
          'revision': 9,
          'alreadyApplied': false,
        };
      await ProgramSetupRepository(functions).updateGuest(
        programId: 'program',
        guest: const ProgramGuestRow(
          guestId: 'guest',
          displayName: 'Neha Mehra',
          phoneE164: '+919876500001',
          email: 'neha@example.com',
          householdId: 'mehra',
          groupIds: ['side', 'friends'],
          invitationStatus: 'notInvited',
          rsvpStatus: 'pending',
          revision: 8,
        ),
        displayName: 'Neha Mehra',
        phoneE164: '+919876500002',
        email: null,
        householdId: 'mehra',
        groupIds: ['friends', 'side'],
      );
      expect(functions.payload, {
        'programId': 'program',
        'guestId': 'guest',
        'phoneE164': '+919876500002',
        'email': null,
      });
    },
  );

  group('guest pickers', () {
    test(
      'listGuestGroups returns every group, empty ones too, in server order',
      () async {
        final functions = _Functions()
          ..response = {
            'programId': 'program',
            'groups': [
              {
                'groupId': 'group-b',
                'label': 'Bride side',
                'dimension': 'side',
                'sortOrder': 0,
                'memberCount': 0,
                'hotelId': null,
                'revision': 1,
              },
              {
                'groupId': 'group-a',
                'label': 'Alumni',
                'dimension': 'table',
                'sortOrder': 2,
                'memberCount': 12,
                'hotelId': 'hotel-1',
                'revision': 3,
              },
            ],
          };
        final groups = await ProgramSetupRepository(
          functions,
        ).listGuestGroups('program');
        expect(functions.calls, ['listProgramGuestGroups']);
        expect(functions.payload, {'programId': 'program'});
        expect(
          [for (final group in groups) group.groupId],
          ['group-b', 'group-a'],
        );
        expect(groups.first.memberCount, 0);
        expect(groups.first.hotelId, isNull);
        expect(groups.last.hotelId, 'hotel-1');
      },
    );

    test(
      'listHouseholds returns every household, empty ones too, by label',
      () async {
        final functions = _Functions()
          ..response = {
            'programId': 'program',
            'guests': <Object?>[],
            'functionGuests': <Object?>[],
            'groups': <Object?>[],
            'households': [
              {
                'householdId': 'household-2',
                'label': 'Verma family',
                'memberGuestIds': ['guest-1'],
                'revision': 2,
              },
              {
                'householdId': 'household-1',
                'label': 'Kapoor family',
                'memberGuestIds': <String>[],
                'revision': 1,
              },
            ],
            'nextCursor': null,
          };
        final households = await ProgramSetupRepository(
          functions,
        ).listHouseholds('program');
        expect(functions.calls, ['listProgramHouseholds']);
        expect(functions.payload, {'programId': 'program'});
        expect(
          [for (final household in households) household.label],
          ['Kapoor family', 'Verma family'],
        );
        expect(households.first.memberGuestIds, isEmpty);
      },
    );
  });

  test(
    'settling a guest answers every detail and leaves the RSVP alone',
    () async {
      Map<String, Object?> option(
        String id,
        String value, {
        bool current = false,
      }) => {
        'assertionId': id,
        'value': value,
        'source': current ? 'manualEntry' : 'manifestRow',
        'observedAtMillis': 1000,
        'current': current,
      };
      final functions = _Functions()
        ..response = {
          'programId': 'program',
          'guests': [
            {
              'guestId': 'guest-1',
              'displayName': 'Asha Example',
              'revision': 4,
              'fields': [
                {
                  'fieldKey': 'displayName',
                  'options': [
                    option('name-1', 'Asha Example', current: true),
                    option('name-2', 'Asha E.'),
                  ],
                },
                {
                  'fieldKey': 'phoneE164',
                  'options': [
                    option('phone-1', '+919900000001', current: true),
                    option('phone-2', '+919900000002'),
                  ],
                },
              ],
            },
          ],
          'truncated': false,
        };
      final repository = ProgramSetupRepository(functions);
      final guest = (await repository.listGuestDifferences(
        'program',
      )).guests.single;
      functions.response = {
        'entityId': 'guest-1',
        'revision': 5,
        'alreadyApplied': false,
      };
      await repository.settleGuestDifference(
        programId: 'program',
        guest: guest,
        choices: {
          ProgramGuestField.displayName:
              guest.fields[ProgramGuestField.displayName]!.last,
          ProgramGuestField.phoneE164:
              guest.fields[ProgramGuestField.phoneE164]!.first,
        },
      );
      expect(functions.payload, {
        'programId': 'program',
        'guestId': 'guest-1',
        'expectedRevision': 4,
        'displayName': 'Asha E.',
        'fieldChoices': {'displayName': 'name-2', 'phoneE164': 'phone-1'},
      });
    },
  );

  group('program lifecycle', () {
    test('archiveProgram and unarchiveProgram fence on revision', () async {
      final functions = _Functions()
        ..response = {
          'entityId': 'program',
          'revision': 8,
          'alreadyApplied': false,
          'anonymizeAtMillis': 1738209600000,
        };
      final repository = ProgramSetupRepository(functions);
      final archived = await repository.archiveProgram(
        programId: 'program',
        expectedRevision: 7,
      );
      expect(archived.revision, 8);
      expect(functions.calls, ['archiveProgram']);
      expect(functions.payload, {
        'programId': 'program',
        'expectedRevision': 7,
      });

      functions.response = {
        'entityId': 'program',
        'revision': 10,
        'alreadyApplied': false,
        'restoredStatus': 'completed',
      };
      final restored = await repository.unarchiveProgram(
        programId: 'program',
        expectedRevision: 8,
      );
      expect(restored.revision, 10);
      expect(functions.calls.last, 'unarchiveProgram');
      expect(functions.payload, {
        'programId': 'program',
        'expectedRevision': 8,
      });
    });

    test('issueHouseholdRsvpLink returns the token and expiry', () async {
      final functions = _Functions()
        ..response = {
          'entityId': 'household-1',
          'token': 'rsvp-token-abc',
          'expiresAtMillis': 1736035200000,
          'alreadyApplied': false,
        };
      final link = await ProgramSetupRepository(functions)
          .issueHouseholdRsvpLink(
            programId: 'program',
            householdId: 'household-1',
          );
      expect(link.token, 'rsvp-token-abc');
      expect(
        link.expiresAt,
        DateTime.fromMillisecondsSinceEpoch(1736035200000),
      );
      expect(functions.calls, ['issueProgramHouseholdRsvpLink']);
      expect(functions.payload, {
        'programId': 'program',
        'householdId': 'household-1',
      });
    });
  });
}

class _Functions extends Fake implements FirebaseFunctions {
  Object? response;
  Object? payload;
  final calls = <String>[];
  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    calls.add(name);
    return _Callable((value) {
      payload = value;
      return response;
    });
  }
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.respond);
  final Object? Function(Object?) respond;
  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result(respond(parameters) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);
  @override
  final T data;
}
