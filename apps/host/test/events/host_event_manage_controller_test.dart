import 'dart:async';
import 'dart:convert';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_callable_responses.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/host_event_manage_controller.dart';
import 'package:catch_insights/data/event_report_repository.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  late FakeEventRepository eventRepository;
  late _FakeEventReports reports;
  late List<String> copiedText;
  late ShareParams? sharedParams;
  late ProviderContainer container;

  setUp(() {
    eventRepository = FakeEventRepository();
    reports = _FakeEventReports();
    copiedText = <String>[];
    sharedParams = null;
    container = ProviderContainer(
      overrides: [
        uidProvider.overrideWithValue(const AsyncData<String?>('host-1')),
        eventRepositoryProvider.overrideWith((ref) => eventRepository),
        eventReportRepositoryProvider.overrideWithValue(reports),
        clipboardSetterProvider.overrideWithValue((ClipboardData data) async {
          copiedText.add(data.text ?? '');
        }),
        externalShareControllerProvider.overrideWithValue(
          ExternalShareController((params) async {
            sharedParams = params;
          }),
        ),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  test(
    'createInviteLink delegates to repository and copies generated URL',
    () async {
      final event = HostOperationsFixtures.privateEvent;
      final controller = container.read(hostEventManageActionsProvider);

      final label = await controller.createInviteLink(
        event: event,
        inviteCode: 'VIP123',
        draft: const HostInviteLinkDraft(
          label: 'Instagram bio',
          source: 'instagram',
        ),
      );

      expect(label, 'Instagram bio');
      expect(eventRepository.createdInviteLinkEventId, event.id);
      expect(eventRepository.createdInviteLinkLabel, 'Instagram bio');
      expect(eventRepository.createdInviteLinkSource, 'instagram');
      expect(copiedText.single, contains('invite=VIP123'));
      expect(copiedText.single, contains('il=v2_invite-link-1_test-token'));
    },
  );

  test('createInviteLink finishes after its auto-disposed provider is gone, '
      'with no Ref use after the await', () async {
    final gate = Completer<void>();
    final slow = _SlowInviteLinkRepository(gate.future);
    final isolated = ProviderContainer.test(
      overrides: [
        uidProvider.overrideWithValue(const AsyncData<String?>('host-1')),
        eventRepositoryProvider.overrideWith((ref) => slow),
        clipboardSetterProvider.overrideWithValue((ClipboardData data) async {
          copiedText.add(data.text ?? '');
        }),
      ],
    );
    // A widget reads the actions without listening, as a tap handler does.
    final pending = isolated
        .read(hostEventManageActionsProvider)
        .createInviteLink(
          event: HostOperationsFixtures.privateEvent,
          inviteCode: 'VIP123',
          draft: const HostInviteLinkDraft(label: 'Instagram bio'),
        );
    // The unlistened provider is disposed while the request waits.
    await isolated.pump();

    gate.complete();
    expect(await pending, 'Instagram bio');
    expect(copiedText.single, contains('invite=VIP123'));
  });

  test('copyInviteLink resolves and copies the opaque token URL', () async {
    final event = HostOperationsFixtures.privateEvent;
    final link = HostOperationsFixtures.inviteLinks.first;
    final controller = container.read(hostEventManageActionsProvider);

    final label = await controller.copyInviteLink(
      event: event,
      inviteCode: 'VIP123',
      link: link,
    );

    expect(label, link.label);
    expect(copiedText.single, contains('invite=VIP123'));
    expect(copiedText.single, contains('il=v2_${link.id}_test-token'));
    expect(eventRepository.requestedInviteLinkTokenId, link.id);
  });

  test(
    'disableInviteLink delegates to repository and returns its label',
    () async {
      final event = HostOperationsFixtures.privateEvent;
      final link = HostOperationsFixtures.inviteLinks.first;
      final controller = container.read(hostEventManageActionsProvider);

      final label = await controller.disableInviteLink(
        event: event,
        link: link,
      );

      expect(label, link.label);
      expect(eventRepository.disabledInviteLinkEventId, event.id);
      expect(eventRepository.disabledInviteLinkId, link.id);
    },
  );

  test('cancelHostedEvent delegates through the booking controller', () async {
    final event = HostOperationsFixtures.privateEvent;
    final controller = container.read(hostEventManageActionsProvider);

    await controller.cancelHostedEvent(event: event);

    expect(eventRepository.hostCancelledEventId, event.id);
  });

  test('deleteUnusedEvent delegates through the booking controller', () async {
    final event = HostOperationsFixtures.privateEvent;
    final controller = container.read(hostEventManageActionsProvider);

    await controller.deleteUnusedEvent(event: event);

    expect(eventRepository.deletedEventId, event.id);
  });

  test('sharePrivateLink delegates to the external share controller', () async {
    final event = HostOperationsFixtures.privateEvent;
    final organizer = HostOperationsFixtures.primaryOrganizer;
    final controller = container.read(hostEventManageActionsProvider);

    await controller.sharePrivateLink(
      organizer: organizer,
      event: event,
      inviteLink: '${Brand.webOrigin}/events/e-1?invite=VIP123',
      l10n: AppLocalizationsEn(),
    );

    expect(sharedParams?.subject, contains(event.title));
    expect(
      sharedParams?.text,
      contains('${Brand.webOrigin}/events/e-1?invite=VIP123'),
    );
  });

  for (final (report, prefix) in [
    (EventReport.guests, 'Ops report: '),
    (EventReport.sales, 'Revenue report: '),
  ]) {
    test('the ${report.name} download shares the server file as it is, also '
        'after its provider is gone', () async {
      final event = HostOperationsFixtures.fullEvent;
      final actions = container.read(hostEventManageActionsProvider);

      final pending = switch (report) {
        EventReport.guests => actions.shareOpsReport(event: event),
        EventReport.sales => actions.shareRevenueReport(event: event),
      };
      // The unlistened provider is disposed while the request waits.
      await container.pump();
      expect(sharedParams, isNull);
      reports.answer.complete((
        fileName: 'harbor-lane-run-2026-12-20-${report.name}.csv',
        csv: 'Guest\r\nAsha Example\r\n',
      ));
      await pending;

      expect(reports.asked, [(event.organizerId, event.id, report)]);
      expect(sharedParams?.subject, '$prefix${event.title}');
      expect(
        sharedParams?.fileNameOverrides?.single,
        'harbor-lane-run-2026-12-20-${report.name}.csv',
      );
      expect(
        utf8.decode(await sharedParams!.files!.single.readAsBytes()),
        'Guest\r\nAsha Example\r\n',
      );
    });
  }

  test('a report the server refuses is not shared', () async {
    final pending = container
        .read(hostEventManageActionsProvider)
        .shareRevenueReport(event: HostOperationsFixtures.fullEvent);
    reports.answer.completeError(StateError('refused'));

    await expectLater(pending, throwsStateError);
    expect(sharedParams, isNull);
  });
}

final class _FakeEventReports extends Fake implements EventReportRepository {
  final answer = Completer<EventReportFile>();
  final asked = <(String, String, EventReport)>[];

  @override
  Future<EventReportFile> export({
    required String organizerId,
    required String eventId,
    required EventReport report,
  }) {
    asked.add((organizerId, eventId, report));
    return answer.future;
  }
}

final class _SlowInviteLinkRepository extends FakeEventRepository {
  _SlowInviteLinkRepository(this.gate);

  final Future<void> gate;

  @override
  Future<CreateEventInviteLinkCallableResponse> createInviteLink({
    required String eventId,
    required String label,
    String? source,
  }) async {
    await gate;
    return super.createInviteLink(
      eventId: eventId,
      label: label,
      source: source,
    );
  }
}
