import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The name a host sees for one answer: the applicant, else the verified
/// name, email or phone, else nothing.
String? hostFormEntryName(HostFormInboxEntry entry) {
  final name =
      entry.application?.applicantDisplayName.trim() ??
      entry.response?.identity.primaryLabel?.trim();
  return name == null || name.isEmpty ? null : name;
}

/// Whether [search] is in the person's name; an empty search finds everyone.
bool hostFormEntryIsNamed(HostFormInboxEntry entry, String search) =>
    (hostFormEntryName(entry) ?? '').toLowerCase().contains(
      search.trim().toLowerCase(),
    );

/// The highlighted answers in one line: "Steady pace · 5 km · Instagram".
String hostFormEntryAnswers(HostFormInboxEntry entry) => [
  for (final highlight
      in entry.response?.highlights ?? const <HostFormResponseHighlight>[])
    ?hostFormAnswerText(highlight.answer),
].join(' · ');

/// One answer as plain text; lists join with commas, blanks are null.
String? hostFormAnswerText(Object? answer) {
  final text = switch (answer) {
    null => null,
    final List<Object?> values =>
      values
          .map((value) => '$value'.trim())
          .where((value) => value.isNotEmpty)
          .join(', '),
    final Map<Object?, Object?> value => value.values.join(', '),
    _ => '$answer',
  };
  final trimmed = text?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// Where an answer came from: the application's source, the response's
/// link label, or the form's direct link.
String hostFormEntrySource(AppLocalizations l10n, HostFormInboxEntry entry) {
  if (entry.application case final application?) {
    return hostApplicationSourceText(l10n, application.sourceKind);
  }
  final label = entry.response?.sourceLabel?.trim();
  return label == null || label.isEmpty
      ? l10n.hostFormResponseDirectSource
      : label;
}

/// How an application reached the host: their form, an import or a
/// connected tool.
String hostApplicationSourceText(
  AppLocalizations l10n,
  HostApplicationSourceKind source,
) => switch (source) {
  HostApplicationSourceKind.native => l10n.hostApplicationsSourceNative,
  HostApplicationSourceKind.tabularImport => l10n.hostApplicationsSourceImport,
  HostApplicationSourceKind.connector => l10n.hostApplicationsSourceConnector,
};

/// How long ago an answer arrived, in words up to a week and then by its date.
String hostFormAgo(AppLocalizations l10n, DateTime at, DateTime now) {
  final age = now.difference(at);
  if (age.isNegative || age.inDays >= 7) return AppTimeFormatters.monthDay(at);
  if (age.inMinutes < 1) return l10n.hostFormsAgoNow;
  if (age.inHours < 1) return l10n.hostFormsAgoMinutes(count: age.inMinutes);
  if (age.inDays < 1) return l10n.hostFormsAgoHours(count: age.inHours);
  return l10n.hostFormsAgoDays(count: age.inDays);
}

/// One answer in a list: the person, where they stand, their highlighted
/// answers and how long ago they sent them.
class HostFormResponseRow extends StatelessWidget {
  const HostFormResponseRow({
    super.key,
    required this.entry,
    required this.now,
    required this.onTap,
    this.action,
  }) : waiting = false;

  /// One person waiting in Applications. Everyone listed waits, so only
  /// someone already in review wears a badge.
  const HostFormResponseRow.waiting({
    super.key,
    required this.entry,
    required this.now,
    required this.onTap,
  }) : action = null,
       waiting = true;

  final HostFormInboxEntry entry;

  /// The clock "2 days ago" reads from.
  final DateTime now;
  final VoidCallback onTap;

  /// Let in, on the form page's waiting rows.
  final CatchRowEndAction? action;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final answers = hostFormEntryAnswers(entry);
    final plain = action == null && !waiting;
    final review =
        entry.application?.reviewStatus ??
        (entry.response?.status == HostFormResponseStatus.withdrawn
            ? HostApplicationReviewStatus.withdrawn
            : null);
    return CatchPersonRow(
      name: hostFormEntryName(entry) ?? l10n.hostFormsAnonymous,
      support: [
        if (answers.isNotEmpty) answers,
        if (plain) hostFormEntrySource(l10n, entry),
      ].join(' · '),
      badge:
          review != null &&
              (plain ||
                  waiting && review == HostApplicationReviewStatus.inReview)
          ? CatchIndexRowBadge(
              label: hostFormReviewText(l10n, review),
              tone: hostFormReviewTone(review),
            )
          : null,
      value: action == null ? hostFormAgo(l10n, entry.submittedAt, now) : null,
      action: action,
      onTap: onTap,
    );
  }
}
