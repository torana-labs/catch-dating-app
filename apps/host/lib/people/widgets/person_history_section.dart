import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_customer_timeline.dart';
import 'package:catch_audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_host_app/people/parts/people_call_row.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The newest messages between the team and a person, latest first: what
/// they wrote, what the team wrote, and the updates and group messages that
/// included them. Three to start with, the rest on Show more.
class HostPersonMessagesSection extends StatefulWidget {
  const HostPersonMessagesSection({
    super.key,
    required this.history,
    required this.now,
    required this.onRetry,
  });

  /// The messages shown before Show more.
  static const int firstShown = 3;

  final HostPersonHistory history;
  final DateTime now;
  final VoidCallback onRetry;

  @override
  State<HostPersonMessagesSection> createState() =>
      _HostPersonMessagesSectionState();
}

class _HostPersonMessagesSectionState extends State<HostPersonMessagesSection> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final history = widget.history;
    final messages = history.messages;
    final shown = _all
        ? messages
        : messages.take(HostPersonMessagesSection.firstShown);
    return switch (history.status) {
      HostPersonHistoryStatus.loading => CatchSkeleton.content(
        child: CatchSection(
          title: l10n.hostPeopleViewMessages,
          children: [
            for (final message in hostPersonHistorySample)
              HostPersonMessageRow(message: message, now: widget.now),
          ],
        ),
      ),
      HostPersonHistoryStatus.error => CatchSection(
        title: l10n.hostPeopleViewMessages,
        more: CatchSectionMore(
          label: l10n.hostPeopleRetry,
          error: l10n.hostPeopleHistoryFailed,
          onPressed: widget.onRetry,
        ),
        children: const [],
      ),
      HostPersonHistoryStatus.ready => CatchSection(
        title: l10n.hostPeopleViewMessages,
        note: history.messagesPartial ? l10n.hostPeopleMessagesPartial : null,
        empty: l10n.hostPeopleMessagesEmpty,
        more: messages.length > shown.length
            ? CatchSectionMore(
                key: const ValueKey<String>('host-person-more-messages'),
                label: l10n.hostPeopleShowMore,
                onPressed: () => setState(() => _all = true),
              )
            : null,
        children: [
          for (final message in shown)
            HostPersonMessageRow(message: message, now: widget.now),
        ],
      ),
    };
  }
}

/// One message: who wrote it, when, and its words.
class HostPersonMessageRow extends StatelessWidget {
  HostPersonMessageRow({required this.message, required this.now})
    : super(key: ValueKey('host-person-message-${message.timelineId}'));

  final HostCustomerTimelineEntry message;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFactRow(
      label: hostPersonMessageTitle(l10n, message),
      value: [
        peopleHistoryDate(message.occurredAt, now),
        ?hostPersonMessageBody(l10n, message),
      ].join('\n'),
    );
  }
}

/// Who wrote it, or what it was part of: an event, a campaign, a message a
/// teammate sent by hand.
String hostPersonMessageTitle(
  AppLocalizations l10n,
  HostCustomerTimelineEntry message,
) => switch (message) {
  HostCustomerReplyTimelineEntry(
    direction: HostWhatsappMessageDirection.inbound,
  ) =>
    l10n.hostPeopleTheyWrote,
  HostCustomerReplyTimelineEntry() => l10n.hostPeopleYouWrote,
  HostCustomerSendTimelineEntry(
    sendKind: HostCustomerTimelineSendKind.manualHandoff,
  ) =>
    l10n.hostPeopleWhatsappByHand,
  HostCustomerSendTimelineEntry(:final name) => name,
  HostCustomerFormTimelineEntry() ||
  HostCustomerEventTimelineEntry() ||
  HostCustomerOutreachTimelineEntry() => '',
};

/// The words of a typed message; for a send, what kind it was and how far it
/// got.
String? hostPersonMessageBody(
  AppLocalizations l10n,
  HostCustomerTimelineEntry message,
) => switch (message) {
  HostCustomerReplyTimelineEntry(:final bodyPreview) => bodyPreview,
  HostCustomerSendTimelineEntry(
    sendKind: HostCustomerTimelineSendKind.manualHandoff,
    :final observation,
  ) =>
    observation == HostCustomerTimelineObservation.hostAssertion
        ? l10n.hostPeopleByHandSent
        : l10n.hostPeopleByHandOpened,
  HostCustomerSendTimelineEntry(:final sendKind, :final status) => [
    sendKind == HostCustomerTimelineSendKind.announcement
        ? l10n.hostPeopleSendUpdate
        : l10n.hostPeopleSendGroup,
    ?_deliveryLabel(l10n, status),
  ].join(' · '),
  HostCustomerFormTimelineEntry() ||
  HostCustomerEventTimelineEntry() ||
  HostCustomerOutreachTimelineEntry() => null,
};

/// How far a send got, from the delivery status on record; a status this
/// build does not know says nothing.
String? _deliveryLabel(AppLocalizations l10n, String status) =>
    switch (status) {
      'pending' || 'sending' => l10n.hostPeopleSendSending,
      'available' || 'accepted' || 'sent' => l10n.hostPeopleSendSent,
      'delivered' => l10n.hostPeopleSendDelivered,
      'read' => l10n.hostPeopleSendRead,
      'replied' => l10n.hostPeopleSendReplied,
      'optedOut' => l10n.hostPeopleSendStopped,
      'failed' || 'suppressed' => l10n.hostMessagesNotDelivered,
      _ => null,
    };

/// The bookings, forms and imports that put a person on the list, newest
/// first. Nothing while the history is read or could not be: the Messages
/// section says so once for both.
class HostPersonOriginsSection extends StatelessWidget {
  const HostPersonOriginsSection({
    super.key,
    required this.origins,
    required this.now,
  });

  final List<HostCustomerOrigin> origins;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostPeopleCameFromTitle,
      empty: l10n.hostPeopleCameFromEmpty,
      children: [
        for (final origin in origins)
          CatchFactRow(
            key: ValueKey<String>('host-person-origin-${origin.originId}'),
            label: hostPersonOriginLabel(l10n, origin.sourceKind),
            value: [
              ?(origin.formTitle ?? origin.eventTitle),
              peopleHistoryDate(origin.observedAt, now),
            ].join(' · '),
          ),
      ],
    );
  }
}

/// Where a record came from, in the words Possible duplicates uses.
String hostPersonOriginLabel(
  AppLocalizations l10n,
  HostCustomerOriginSourceKind kind,
) => switch (kind) {
  HostCustomerOriginSourceKind.catchBooking =>
    l10n.hostPeopleDuplicatesSourceCatchBooking,
  HostCustomerOriginSourceKind.hostImport =>
    l10n.hostPeopleDuplicatesSourceImport,
  HostCustomerOriginSourceKind.hostManual =>
    l10n.hostPeopleDuplicatesSourceManual,
  HostCustomerOriginSourceKind.webOtp => l10n.hostPeopleDuplicatesSourceWeb,
  HostCustomerOriginSourceKind.providerSync =>
    l10n.hostPeopleDuplicatesSourceProvider,
  HostCustomerOriginSourceKind.hostForm => l10n.hostPeopleDuplicatesSourceForm,
};

/// What a person answered about WhatsApp messages, exactly as recorded: one
/// row per purpose they were asked about, or one row when the record names no
/// purpose. No answer reads as not on record, never as a yes or a no.
class HostPersonWhatsappSection extends StatelessWidget {
  const HostPersonWhatsappSection({
    super.key,
    required this.permission,
    required this.now,
    this.paused = false,
  });

  final HostCustomerWhatsappPermission permission;
  final DateTime now;

  /// The team stopped WhatsApp messages to them, whatever they answered.
  final bool paused;

  /// The purpose the answer's form and proof belong to, as the server picks
  /// it: news and offers first.
  static const _purposes = ['marketing', 'eventOperations'];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final asked = [
      for (final purpose in _purposes)
        if (permission.purposes[purpose] case final answer?) (purpose, answer),
    ];
    return CatchSection(
      title: l10n.hostPeopleWhatsappTitle,
      note: paused ? l10n.hostPeopleWhatsappPaused : null,
      children: [
        if (asked.isEmpty)
          HostPersonWhatsappRow(
            id: 'any',
            now: now,
            title: l10n.hostPeopleWhatsappAny,
            status: permission.effectiveStatus,
            decidedAt: permission.decisionAt,
            formTitle: permission.sourceFormTitle,
            proven:
                permission.evidenceStatus !=
                HostCustomerPermissionEvidenceStatus.incomplete,
          ),
        for (final (index, (purpose, answer)) in asked.indexed)
          HostPersonWhatsappRow(
            id: purpose,
            now: now,
            title: purpose == 'marketing'
                ? l10n.hostPeopleWhatsappMarketing
                : l10n.hostPeopleWhatsappEvents,
            status: answer.status,
            decidedAt: answer.decisionAt,
            formTitle: index == 0 ? permission.sourceFormTitle : null,
            proven:
                answer.evidenceStatus !=
                HostCustomerPermissionEvidenceStatus.incomplete,
            usable: answer.deliveryAvailable,
          ),
      ],
    );
  }
}

/// One recorded answer: what it is about, then the answer and its proof.
class HostPersonWhatsappRow extends StatelessWidget {
  const HostPersonWhatsappRow({
    super.key,
    required this.id,
    required this.now,
    required this.title,
    required this.status,
    required this.decidedAt,
    required this.formTitle,
    required this.proven,
    this.usable = true,
  });

  final String id;
  final DateTime now;
  final String title;
  final HostAudiencePermissionStatus status;
  final DateTime? decidedAt;
  final String? formTitle;

  /// The answer is stored with its proof, or the record cannot say.
  final bool proven;

  /// The answer covers the phone number on this record.
  final bool usable;

  @override
  Widget build(BuildContext context) {
    final formTitle = this.formTitle;
    final decidedAt = this.decidedAt;
    final l10n = context.l10n;
    final date = decidedAt == null ? null : peopleHistoryDate(decidedAt, now);
    final proof = !proven
        ? l10n.hostPeopleWhatsappNoProof
        : formTitle != null && date != null
        ? l10n.hostPeopleWhatsappInForm(form: formTitle, date: date)
        : date;
    final otherNumber =
        status == HostAudiencePermissionStatus.optedIn && !usable;
    return CatchFactRow(
      key: ValueKey<String>('host-person-whatsapp-$id'),
      label: title,
      value: switch (status) {
        HostAudiencePermissionStatus.unknown => l10n.hostPeopleWhatsappUnknown,
        HostAudiencePermissionStatus.optedIn ||
        HostAudiencePermissionStatus.optedOut => [
          status == HostAudiencePermissionStatus.optedIn
              ? l10n.hostPeopleWhatsappYes
              : l10n.hostPeopleWhatsappNo,
          ?proof,
          if (otherNumber) l10n.hostPeopleWhatsappOtherNumber,
        ].join(' · '),
      },
    );
  }
}
