import 'dart:async';

import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/hosts/people/people_fixtures.dart';

/// Gives each read of the list its own pager, as the repository does.
class _Contacts extends Fake implements HostContactsRepository {
  final pagers = <_Pager>[];

  @override
  Stream<HostContactDirectory> watchDirectory(String organizerId) =>
      Stream.value(
        const HostContactDirectory({
          'summary': {'contactCount': 3},
          'segmentCounts': <String, Object?>{},
        }),
      );

  @override
  LivePager<HostAudienceContact> watchContacts(
    String organizerId, {
    required HostAudienceQuery query,
    int pageSize = 30,
  }) {
    final pager = _Pager();
    pagers.add(pager);
    addTearDown(pager.close);
    return pager;
  }
}

class _Pager implements LivePager<HostAudienceContact> {
  final controller =
      StreamController<LivePages<HostAudienceContact>>.broadcast();

  @override
  Stream<LivePages<HostAudienceContact>> get pages => controller.stream;

  @override
  void loadMore() {}

  Future<void> close() => controller.close();
}

void main() {
  test('a late page cannot overwrite a refreshed People list', () async {
    final contacts = _Contacts();
    final container = ProviderContainer.test(
      overrides: [hostContactsRepositoryProvider.overrideWithValue(contacts)],
    );
    const request = HostPeopleRequest(organizerId: 'org');
    final provider = hostPeopleDirectoryProvider(request);
    container.listen(provider, (_, _) {});
    List<String> shown() => [
      for (final contact in container.read(provider).requireValue.contacts)
        contact.contactId,
    ];

    final before = contacts.pagers.single;
    before.controller.add(
      LivePages(items: peopleContacts.take(1).toList(), hasMore: true),
    );
    await flushTestEventQueue();
    expect(shown(), ['rk']);

    container.read(hostPeopleReadActionsProvider).retryHostPeopleReads(request);
    await flushTestEventQueue();
    contacts.pagers.last.controller.add(
      LivePages(items: peopleContacts.take(3).toList(), hasMore: false),
    );
    await flushTestEventQueue();
    expect(contacts.pagers, hasLength(2));
    expect(shown(), ['rk', 'dp', 'as']);

    before.controller.add(
      LivePages(items: peopleContacts.take(2).toList(), hasMore: true),
    );
    await flushTestEventQueue();
    expect(shown(), ['rk', 'dp', 'as']);
  });
}
