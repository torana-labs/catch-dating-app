import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_signup_source.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Setup step two: the logo, a line about the nights, what the page runs,
/// the optional "how did you hear" question, where its link will live, and
/// the ad-matching notice before the page is created.
class HostSetupDetailsBody extends StatelessWidget {
  const HostSetupDetailsBody({
    super.key,
    required this.state,
    required this.onPickLogo,
    required this.onDescriptionChanged,
    required this.onToggleFormat,
    required this.onSignupSourceChanged,
    this.logoBytes,
    this.logoError,
  });

  final HostSetupState state;

  final VoidCallback onPickLogo;

  /// The picked logo, which uploads once the page exists.
  final Uint8List? logoBytes;
  final ValueChanged<String> onDescriptionChanged;
  final ValueChanged<HostSetupFormat> onToggleFormat;

  /// One tap on an answer; null is Skip.
  final ValueChanged<OrganizerSignupSource?> onSignupSourceChanged;

  /// Why the last pick brought no logo.
  final String? logoError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final formats = state.formats;
    return CatchPageBody.sections([
      CatchFormScope(
        limits: _limits,
        child: CatchSection(
          children: [
            CatchControlField(
              label: l10n.hostOnboardingClaimFieldPhoto,
              optional: true,
              help: state.hasLogo
                  ? l10n.hostOnboardingDetailsLogoAdded
                  : l10n.hostOnboardingDetailsLogoNote,
              error: logoError,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: CatchAvatar.system(
                  key: const ValueKey<String>('host-setup-logo'),
                  size: CatchAvatarSize.xl,
                  name: state.name,
                  imageBytes: logoBytes,
                  color: _avatarColor(formats),
                  variant: CatchAvatarVariant.square,
                  editLabel: state.hasLogo
                      ? l10n.hostOnboardingDetailsChangeLogo
                      : l10n.hostOnboardingDetailsAddLogo,
                  onEdit: onPickLogo,
                ),
              ),
            ),
            CatchTextField.paragraph(
              key: const ValueKey<String>('host-setup-description'),
              field: _DetailsField.description,
              label: l10n.hostOnboardingDetailsAbout,
              value: state.description,
              example: l10n.hostOnboardingDetailsAboutPlaceholder,
              onChanged: onDescriptionChanged,
            ),
            CatchControlField(
              label: l10n.hostOnboardingDetailsFormats,
              optional: true,
              child: CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                wrap: true,
                children: [
                  for (final format in HostSetupFormat.values)
                    CatchChip.choice(
                      key: ValueKey<String>('host-setup-format-${format.name}'),
                      label: _formatLabel(l10n, format),
                      selected: formats.contains(format),
                      mode: CatchChipMode.multiple,
                      dot: _catchFormat(format),
                      colourWhenSelected: true,
                      onPressed: () => onToggleFormat(format),
                    ),
                ],
              ),
            ),
            CatchChoiceField<OrganizerSignupSource>(
              key: const ValueKey<String>('host-setup-signup-source'),
              label: l10n.hostOnboardingSignupSourceTitle,
              help: l10n.hostOnboardingSignupSourceNote,
              placeholder: l10n.coreCatchFieldVisiblecopySelect,
              optional: true,
              value: state.draft.signupSource,
              options: [
                for (final source in OrganizerSignupSource.values)
                  CatchSelectionMenuItem(
                    value: source,
                    label: _signupSourceLabel(l10n, source),
                  ),
              ],
              onChanged: onSignupSourceChanged,
            ),
          ],
        ),
      ),
      CatchSection(
        title: l10n.hostOnboardingPageKicker,
        children: [
          CatchText(l10n.hostOnboardingDetailsPagePending),
          CatchText(
            l10n.hostOnboardingDetailsDomainNote,
            tone: CatchTextTone.secondary,
          ),
        ],
      ),
    ], lane: CatchPageBodySize.reading);
  }
}

enum _DetailsField { description }

final _limits = <Object, CatchFieldLimits>{
  _DetailsField.description:
      CatchContractConstraints.createOrganizerCallablePayloadDescription.limits,
};

String _signupSourceLabel(
  AppLocalizations l10n,
  OrganizerSignupSource source,
) => switch (source) {
  OrganizerSignupSource.metaAd => l10n.hostOnboardingSignupSourceMetaAd,
  OrganizerSignupSource.googleSearch =>
    l10n.hostOnboardingSignupSourceGoogleSearch,
  OrganizerSignupSource.instagramPost =>
    l10n.hostOnboardingSignupSourceInstagramPost,
  OrganizerSignupSource.friendOrHost =>
    l10n.hostOnboardingSignupSourceFriendOrHost,
  OrganizerSignupSource.teamOutreach =>
    l10n.hostOnboardingSignupSourceTeamOutreach,
  OrganizerSignupSource.other => l10n.hostOnboardingSignupSourceOther,
};

String _formatLabel(AppLocalizations l10n, HostSetupFormat format) =>
    switch (format) {
      HostSetupFormat.games => l10n.hostOnboardingFormatGames,
      HostSetupFormat.run => l10n.hostOnboardingFormatRun,
      HostSetupFormat.dinner => l10n.hostOnboardingFormatDinner,
      HostSetupFormat.courts => l10n.hostOnboardingFormatCourts,
      HostSetupFormat.nightsOut => l10n.hostOnboardingFormatNightsOut,
    };

CatchFormat _catchFormat(HostSetupFormat format) => switch (format) {
  HostSetupFormat.games => CatchFormat.games,
  HostSetupFormat.run => CatchFormat.run,
  HostSetupFormat.dinner => CatchFormat.dinner,
  HostSetupFormat.courts => CatchFormat.courts,
  HostSetupFormat.nightsOut => CatchFormat.nightsOut,
};

/// The logo stand-in takes the colour of the first format picked.
CatchAvatarColor? _avatarColor(Set<HostSetupFormat> formats) {
  if (formats.isEmpty) return null;
  return switch (HostSetupFormat.values.firstWhere(formats.contains)) {
    HostSetupFormat.games => CatchAvatarColor.games,
    HostSetupFormat.run => CatchAvatarColor.run,
    HostSetupFormat.dinner => CatchAvatarColor.dinner,
    HostSetupFormat.courts => CatchAvatarColor.courts,
    HostSetupFormat.nightsOut => CatchAvatarColor.nightsOut,
  };
}
