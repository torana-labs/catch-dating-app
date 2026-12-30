import 'dart:convert';
import 'dart:io';

import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

Set<OrganizerPermission> _host(Map<String, List<String>>? stored) =>
    organizerPermissionsFor(
      uid: 'host-1',
      isOwner: false,
      isHost: true,
      hostPermissions: stored,
    );

void main() {
  test('the app says what the one permissions document says', () {
    final document =
        jsonDecode(
              File(
                '../../contracts/shared/organizer_permissions.schema.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final names =
        (((document['definitions'] as Map)['permissions'] as Map)['items']
                as Map)['enum']
            as List;
    expect(OrganizerPermission.everything.names, names);
    expect(
      OrganizerPermission.beforePermissions.names,
      unorderedEquals(document['x-before-permissions'] as List),
    );
    final brings = document['x-permission-brings'] as Map;
    for (final permission in OrganizerPermission.values) {
      expect(
        OrganizerPermission.withNeeds({permission}).names,
        unorderedEquals([
          permission.name,
          ...?(brings[permission.name] as List?),
        ]),
      );
    }
  });

  test('a host holds only what the owner turned on', () {
    expect(
      _host({
        'host-1': ['door'],
      }),
      {OrganizerPermission.door},
    );
    expect(
      _host({
        'host-2': ['money'],
      }),
      isEmpty,
    );
    expect(
      _host({
        'host-1': ['door', 'later'],
      }),
      {OrganizerPermission.door},
    );
  });

  test('before the owner chooses, hosts keep all but money and contacts', () {
    expect(OrganizerPermission.everything.difference(_host(null)), {
      OrganizerPermission.contacts,
      OrganizerPermission.sales,
      OrganizerPermission.money,
    });
  });

  test('the owner holds everything and a stranger nothing', () {
    Set<OrganizerPermission> of({required bool owner}) =>
        organizerPermissionsFor(
          uid: 'someone',
          isOwner: owner,
          isHost: owner,
          hostPermissions: const {
            'someone': ['money'],
          },
        );
    expect(of(owner: true), OrganizerPermission.values.toSet());
    expect(of(owner: false), isEmpty);
  });

  test('messages and contacts bring guests, and go with it', () {
    final on = OrganizerPermission.toggled(
      const {OrganizerPermission.door},
      OrganizerPermission.contacts,
      on: true,
    );
    expect(on, {
      OrganizerPermission.door,
      OrganizerPermission.guests,
      OrganizerPermission.contacts,
    });
    expect(
      OrganizerPermission.toggled(on, OrganizerPermission.guests, on: false),
      {OrganizerPermission.door},
    );
  });
}
