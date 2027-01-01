import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Setup step one when Catch found pages for the number: "Is this you?".
/// Each page shows its name, city, logo and why it was found; "This is me"
/// claims it and "None of these" starts a new page instead.
class HostSetupFoundBody extends StatelessWidget {
  const HostSetupFoundBody({
    super.key,
    required this.candidates,
    required this.onClaim,
    required this.onNotMe,
  });

  final List<ClaimableOrganizer> candidates;
  final ValueChanged<ClaimableOrganizer> onClaim;
  final VoidCallback onNotMe;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody.sections([
      CatchText(l10n.hostOnboardingFoundLead, tone: CatchTextTone.secondary),
      CatchSection(
        children: [
          for (final candidate in candidates)
            CatchPersonRow(
              key: ValueKey<String>(
                'host-setup-found-${candidate.organizerId}',
              ),
              name: candidate.prefill.name ?? candidate.organizerId,
              imageUrl: candidate.prefill.photoUrl,
              support: [
                ?candidate.prefill.cityName,
                ?candidate.prefill.categoryLabel,
                if (candidate.claimPending) l10n.hostOnboardingFoundPending,
                for (final source in candidate.sources)
                  hostSetupClaimSourceLabel(l10n, source),
              ].join(' · '),
              onTap: () => onClaim(candidate),
            ),
        ],
      ),
      CatchButton(
        key: const ValueKey<String>('host-setup-found-not-me'),
        label: l10n.hostOnboardingFoundNotMe,
        variant: CatchButtonVariant.secondary,
        onPressed: onNotMe,
        fullWidth: true,
      ),
    ], lane: CatchPageBodySize.reading);
  }
}

/// The claim form for the page "This is me" picked: the claimant's name and
/// role. Catch's team reviews the claim before handing the page over.
class HostSetupClaimFormBody extends StatelessWidget {
  const HostSetupClaimFormBody({
    super.key,
    required this.organizer,
    required this.claimantName,
    required this.role,
    required this.onNameChanged,
    required this.onRoleChanged,
  });

  final ClaimableOrganizer organizer;
  final String claimantName;
  final OrganizerClaimRole? role;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<OrganizerClaimRole> onRoleChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody.sections([
      CatchStack(
        children: [
          if (organizer.prefill.name case final name?)
            CatchText(name, variant: CatchTextVariant.pageTitle),
          CatchText(
            l10n.hostOnboardingClaimLead,
            tone: CatchTextTone.secondary,
          ),
        ],
      ),
      CatchFormScope(
        limits: _limits,
        child: CatchSection(
          children: [
            CatchTextField(
              key: const ValueKey<String>('host-setup-claim-name'),
              field: _ClaimField.name,
              label: l10n.hostOnboardingClaimName,
              value: claimantName,
              example: l10n.hostOnboardingClaimNamePlaceholder,
              mode: CatchTextFieldMode.name,
              onChanged: onNameChanged,
            ),
            CatchChoiceField<OrganizerClaimRole>(
              key: const ValueKey<String>('host-setup-claim-role'),
              label: l10n.hostOnboardingClaimRole,
              value: role,
              options: [
                for (final option in OrganizerClaimRole.values)
                  CatchSelectionMenuItem(
                    value: option,
                    label: hostSetupClaimRoleLabel(l10n, option),
                  ),
              ],
              onChanged: (role) {
                if (role != null) onRoleChanged(role);
              },
            ),
          ],
        ),
      ),
    ], lane: CatchPageBodySize.reading);
  }
}

enum _ClaimField { name }

final _limits = <Object, CatchFieldLimits>{
  _ClaimField.name: CatchContractConstraints
      .requestOrganizerClaimCallablePayloadRequesterName
      .limits,
};

/// The claim is sent: what the page already has, what the host adds once it
/// is theirs, and the website's instant Instagram or Luma check.
class HostSetupClaimSentBody extends StatelessWidget {
  const HostSetupClaimSentBody({
    super.key,
    required this.organizer,
    required this.onVerify,
  });

  final ClaimableOrganizer organizer;
  final VoidCallback onVerify;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = organizer.prefill.name;
    return CatchPageBody.sections([
      CatchStack(
        children: [
          CatchText(
            l10n.hostOnboardingClaimSentTitle,
            variant: CatchTextVariant.pageTitle,
          ),
          if (name != null)
            CatchText(
              l10n.hostOnboardingClaimSentLead(name: name),
              tone: CatchTextTone.secondary,
            ),
        ],
      ),
      for (final (key, title, fields) in [
        ('host-setup-claim-has', l10n.hostOnboardingClaimHas, organizer.filled),
        (
          'host-setup-claim-needs',
          l10n.hostOnboardingClaimNeeds,
          organizer.missing,
        ),
      ])
        if (fields.isNotEmpty)
          CatchSection(
            title: title,
            children: [
              CatchText(
                [
                  for (final field in fields)
                    hostSetupClaimFieldLabel(l10n, field),
                ].join(' · '),
                key: ValueKey<String>(key),
              ),
            ],
          ),
      CatchStack(
        children: [
          CatchText(
            l10n.hostOnboardingClaimVerifyNote,
            tone: CatchTextTone.secondary,
          ),
          CatchButton(
            key: const ValueKey<String>('host-setup-claim-verify'),
            label: l10n.hostOnboardingClaimVerify,
            variant: CatchButtonVariant.secondary,
            onPressed: onVerify,
            fullWidth: true,
          ),
        ],
      ),
    ], lane: CatchPageBodySize.reading);
  }
}

/// Why a page was found, in plain words.
String hostSetupClaimSourceLabel(
  AppLocalizations l10n,
  ClaimableOrganizerSource source,
) => switch (source) {
  ClaimableOrganizerSource.selfVerifiedSubmitter =>
    l10n.hostOnboardingFoundSourceSelfVerified,
  ClaimableOrganizerSource.salesCrmVerified =>
    l10n.hostOnboardingFoundSourceCrm,
  ClaimableOrganizerSource.publicPage =>
    l10n.hostOnboardingFoundSourcePublicPage,
  ClaimableOrganizerSource.staffEntered => l10n.hostOnboardingFoundSourceStaff,
};

String hostSetupClaimRoleLabel(
  AppLocalizations l10n,
  OrganizerClaimRole role,
) => switch (role) {
  OrganizerClaimRole.owner => l10n.hostOnboardingClaimRoleOwner,
  OrganizerClaimRole.founder => l10n.hostOnboardingClaimRoleFounder,
  OrganizerClaimRole.manager => l10n.hostOnboardingClaimRoleManager,
  OrganizerClaimRole.marketer => l10n.hostOnboardingClaimRoleMarketer,
  OrganizerClaimRole.venueManager => l10n.hostOnboardingClaimRoleVenueManager,
  OrganizerClaimRole.other => l10n.hostOnboardingClaimRoleOther,
};

String hostSetupClaimFieldLabel(
  AppLocalizations l10n,
  ClaimableOrganizerField field,
) => switch (field) {
  ClaimableOrganizerField.name => l10n.hostOnboardingClaimFieldName,
  ClaimableOrganizerField.description =>
    l10n.hostOnboardingClaimFieldDescription,
  ClaimableOrganizerField.city => l10n.hostOnboardingClaimFieldCity,
  ClaimableOrganizerField.organizerType =>
    l10n.hostOnboardingClaimFieldOrganizerType,
  ClaimableOrganizerField.photo => l10n.hostOnboardingClaimFieldPhoto,
  ClaimableOrganizerField.instagramHandle =>
    l10n.hostOnboardingClaimFieldInstagram,
};
