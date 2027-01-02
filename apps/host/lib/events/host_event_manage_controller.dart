import 'dart:ui';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_invite_link.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_insights/data/event_report_repository.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_l10n/generated/structured_domain_copy.g.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/event/event_invite_share_copy.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_event_manage_controller.g.dart';

@riverpod
HostEventManageActions hostEventManageActions(Ref ref) =>
    HostEventManageController(ref);

abstract interface class HostEventManageActions {
  Future<String> createInviteLink({
    required Event event,
    required String inviteCode,
    required HostInviteLinkDraft draft,
  });

  Future<String> copyInviteLink({
    required Event event,
    required String inviteCode,
    required EventInviteLink link,
  });

  Future<String> disableInviteLink({
    required Event event,
    required EventInviteLink link,
  });

  Future<void> sharePrivateLink({
    required Organizer organizer,
    required Event event,
    required String inviteLink,
    required AppLocalizations l10n,
    Rect? origin,
  });

  /// Shares the event's guest list as the server's CSV file.
  Future<void> shareOpsReport({required Event event, Rect? origin});

  /// Shares the event's payments as the server's CSV file. The server refuses
  /// anyone but the organizer's owner.
  Future<void> shareRevenueReport({required Event event, Rect? origin});

  Future<void> cancelHostedEvent({required Event event});

  Future<void> deleteUnusedEvent({required Event event});
}

/// Each action reads everything it needs from [_ref] before its first
/// `await`: the provider is auto-disposed, and a widget that reads it without
/// listening can let it go while the action waits, after which the Ref throws.
/// The Firestore listeners an action changes (invite links, the event, its
/// roster) deliver the write themselves, so no action invalidates them.
class HostEventManageController implements HostEventManageActions {
  HostEventManageController(this._ref);

  static final createInviteLinkMutation = Mutation<String>();
  static final copyInviteLinkMutation = Mutation<String>();
  static final disableInviteLinkMutation = Mutation<String>();
  static final sharePrivateLinkMutation = Mutation<void>();

  /// Copies any event's link.
  static final copyLinkMutation = Mutation<void>();

  /// Shares a public event's link.
  static final shareLinkMutation = Mutation<void>();
  static final shareOpsReportMutation = Mutation<void>();
  static final shareRevenueReportMutation = Mutation<void>();

  final Ref _ref;

  @override
  Future<String> createInviteLink({
    required Event event,
    required String inviteCode,
    required HostInviteLinkDraft draft,
  }) async {
    final events = _ref.read(eventRepositoryProvider);
    final clipboard = _ref.read(clipboardControllerProvider);
    final response = await events.createInviteLink(
      eventId: event.id,
      label: draft.label,
      source: draft.source,
    );
    final url = hostInviteLinkUrl(
      event: event,
      inviteCode: inviteCode,
      inviteLinkId: response.inviteToken,
    );
    await clipboard.copyText(url);
    return response.label;
  }

  @override
  Future<String> copyInviteLink({
    required Event event,
    required String inviteCode,
    required EventInviteLink link,
  }) async {
    final events = _ref.read(eventRepositoryProvider);
    final clipboard = _ref.read(clipboardControllerProvider);
    final token = await events.getInviteLinkToken(
      eventId: event.id,
      inviteLinkId: link.id,
    );
    final url = hostInviteLinkUrl(
      event: event,
      inviteCode: inviteCode,
      inviteLinkId: token,
    );
    await clipboard.copyText(url);
    return link.label;
  }

  @override
  Future<String> disableInviteLink({
    required Event event,
    required EventInviteLink link,
  }) async {
    await _ref
        .read(eventRepositoryProvider)
        .disableInviteLink(eventId: event.id, inviteLinkId: link.id);
    return link.label;
  }

  @override
  Future<void> sharePrivateLink({
    required Organizer organizer,
    required Event event,
    required String inviteLink,
    required AppLocalizations l10n,
    Rect? origin,
  }) {
    return _ref
        .read(externalShareControllerProvider)
        .shareText(
          text: EventInviteShareCopy.hostPrivateInviteText(
            event: event,
            l10n: l10n,
            organizerName: organizer.name,
            inviteLink: inviteLink,
          ),
          subject: EventInviteShareCopy.subject(event, l10n),
          origin: origin,
        );
  }

  @override
  Future<void> shareOpsReport({required Event event, Rect? origin}) =>
      _shareReport(
        event,
        EventReport.guests,
        subjectPrefix: StructuredDomainCopy.hostOpsReportSubjectPrefix,
        origin: origin,
      );

  @override
  Future<void> shareRevenueReport({required Event event, Rect? origin}) =>
      _shareReport(
        event,
        EventReport.sales,
        subjectPrefix: StructuredDomainCopy.hostRevenueReportSubjectPrefix,
        origin: origin,
      );

  @override
  Future<void> cancelHostedEvent({required Event event}) => _ref
      .read(hostEventBookingControllerProvider.notifier)
      .cancelHostedEvent(event: event);

  @override
  Future<void> deleteUnusedEvent({required Event event}) => _ref
      .read(hostEventBookingControllerProvider.notifier)
      .deleteHostedEvent(event: event);

  Future<void> _shareReport(
    Event event,
    EventReport report, {
    required String subjectPrefix,
    required Rect? origin,
  }) async {
    final share = _ref.read(externalShareControllerProvider);
    final file = await _ref
        .read(eventReportRepositoryProvider)
        .export(
          organizerId: event.organizerId,
          eventId: event.id,
          report: report,
        );
    final subject = '$subjectPrefix${event.title}';
    await share.shareCsvFile(
      csv: file.csv,
      fileName: file.fileName,
      subject: subject,
      text: subject,
      origin: origin,
    );
  }
}

class HostInviteLinkDraft {
  const HostInviteLinkDraft({required this.label, this.source});

  final String label;
  final String? source;
}

String hostInviteLinkUrl({
  required Event event,
  required String inviteCode,
  required String inviteLinkId,
}) {
  return AppDeepLinks.event(
    eventId: event.id,
    inviteCode: inviteCode,
    inviteLinkId: inviteLinkId,
  ).toString();
}
