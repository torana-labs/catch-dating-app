import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_kernel/phone_display.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One possible duplicate: what the review found under it both people with
/// their phone, email, source and account, then what to decide. A pair to
/// review offers Merge and Not the same person; a pair marked different
/// offers Show again.
class HostDuplicatePairSection extends StatelessWidget {
  const HostDuplicatePairSection({
    super.key,
    required this.pair,
    required this.marked,
    required this.onDecide,
    this.attempt,
  });

  final HostContactMergeCandidate pair;

  /// The pair is marked as different people.
  final bool marked;
  final ValueChanged<HostDuplicateDecision> onDecide;

  /// The last decision about this pair.
  final HostDuplicateAttempt? attempt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      children: [
        CatchSection(
          title: [
            for (final kind in HostContactMergeMatchKind.values)
              if (pair.matchKinds.contains(kind))
                hostDuplicateEvidenceLabel(l10n, kind),
          ].join(' · '),
          note: l10n.hostPeopleDuplicatesSharedNights(
            count: pair.sharedEventCount,
          ),
          children: [
            // Two people to compare, so nothing about them is cut.
            for (final person in pair.contacts)
              CatchFactRow(
                label: person.displayName,
                value: hostDuplicateFacts(l10n, person),
              ),
          ],
        ),
        if (attempt?.error case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.organizer),
        if (marked && !pair.canReopen)
          CatchText(
            l10n.hostPeopleDuplicatesReopenOwnerOnly,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          )
        else
          CatchStack(
            direction: CatchStackDirection.row,
            wrap: true,
            children: [
              for (final (decision, label) in [
                if (marked)
                  (
                    HostDuplicateDecision.reopen,
                    l10n.hostPeopleDuplicatesReopen,
                  )
                else ...[
                  (HostDuplicateDecision.merge, l10n.hostPeopleDuplicatesMerge),
                  (
                    HostDuplicateDecision.different,
                    l10n.hostPeopleDuplicatesDifferent,
                  ),
                ],
              ])
                CatchButton(
                  key: ValueKey<String>(
                    'host-duplicate-${decision.name}-${pair.candidateId}',
                  ),
                  label: label,
                  variant: decision == HostDuplicateDecision.different
                      ? CatchButtonVariant.quiet
                      : CatchButtonVariant.secondary,
                  status:
                      attempt?.decision == decision && attempt?.error == null
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: () => onDecide(decision),
                ),
            ],
          ),
      ],
    );
  }
}

/// What tells one of two people from the other: their phone and email, then
/// where the record came from and whether they have an account.
String hostDuplicateFacts(
  AppLocalizations l10n,
  HostContactMergeCandidateContact person,
) => [
  if (person.phoneE164 case final phone?) phoneForReading(phone),
  ?person.email,
  if (person.phoneE164 == null && person.email == null)
    l10n.hostPeopleDuplicatesNoContact,
  [
    hostDuplicateSourceLabel(l10n, person.primarySource),
    if (person.linkedAccount) l10n.hostPeopleDuplicatesCatchAccount,
  ].join(' · '),
].join('\n');

/// The evidence a pair rests on, as the review names it.
String hostDuplicateEvidenceLabel(
  AppLocalizations l10n,
  HostContactMergeMatchKind kind,
) => switch (kind) {
  HostContactMergeMatchKind.sameVerifiedUid =>
    l10n.hostPeopleDuplicatesEvidenceAccount,
  HostContactMergeMatchKind.sameVerifiedPhone =>
    l10n.hostPeopleDuplicatesEvidenceVerifiedPhone,
  HostContactMergeMatchKind.sameImportedPhone =>
    l10n.hostPeopleDuplicatesEvidenceImportedPhone,
  HostContactMergeMatchKind.sameEmail => l10n.hostPeopleDuplicatesEvidenceEmail,
};

/// Where a record first came from.
String hostDuplicateSourceLabel(AppLocalizations l10n, String source) =>
    switch (source) {
      'catchBooking' => l10n.hostPeopleDuplicatesSourceCatchBooking,
      'hostImport' => l10n.hostPeopleDuplicatesSourceImport,
      'webOtp' => l10n.hostPeopleDuplicatesSourceWeb,
      'providerSync' => l10n.hostPeopleDuplicatesSourceProvider,
      'hostForm' => l10n.hostPeopleDuplicatesSourceForm,
      _ => l10n.hostPeopleDuplicatesSourceManual,
    };
