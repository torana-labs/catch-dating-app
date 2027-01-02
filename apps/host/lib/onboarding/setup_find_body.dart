import 'package:catch_host_app/onboarding/setup_claim_body.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Setup step one, "Start your page": the page's name and where it runs. Pages
/// Catch found for the number stand under it as "Is this you?", each with why it
/// was found; one opens its claim.
class HostSetupFindBody extends StatelessWidget {
  const HostSetupFindBody({
    super.key,
    required this.state,
    required this.cities,
    required this.onNameChanged,
    required this.onCityChanged,
    required this.onAreaChanged,
    this.candidates = const [],
    required this.onClaim,
    this.searchError,
    this.onRetrySearch,
  });

  final HostSetupState state;

  /// The cities a host can start a page in.
  final List<CityOption> cities;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onCityChanged;
  final ValueChanged<String> onAreaChanged;

  /// The pages found for the number.
  final List<ClaimableOrganizer> candidates;
  final ValueChanged<ClaimableOrganizer> onClaim;

  /// Why the search for this person's page failed; they can still start one.
  final Object? searchError;
  final VoidCallback? onRetrySearch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody.sections([
      CatchText(l10n.hostOnboardingStartLead, tone: CatchTextTone.secondary),
      CatchFormScope(
        limits: _limits,
        child: CatchSection(
          children: [
            CatchTextField(
              key: const ValueKey<String>('host-setup-name'),
              field: _StartField.name,
              label: l10n.hostOnboardingStartName,
              value: state.name,
              example: l10n.hostOnboardingStartNamePlaceholder,
              mode: CatchTextFieldMode.name,
              onChanged: onNameChanged,
            ),
            CatchChoiceField<String>(
              key: const ValueKey<String>('host-setup-city'),
              label: l10n.hostsHostOrganizerProfileLabelCity,
              help: l10n.hostOnboardingStartCityHelp,
              value:
                  cities.any((city) => city.effectiveMarketId == state.cityId)
                  ? state.cityId
                  : null,
              options: [
                for (final city in cities)
                  CatchSelectionMenuItem(
                    value: city.effectiveMarketId,
                    label: city.label,
                  ),
              ],
              onChanged: (id) {
                if (id != null) onCityChanged(id);
              },
            ),
            CatchTextField(
              key: const ValueKey<String>('host-setup-area'),
              field: _StartField.area,
              label: l10n.hostOnboardingStartArea,
              value: state.area,
              example: l10n.hostOnboardingStartAreaPlaceholder,
              mode: CatchTextFieldMode.name,
              onChanged: onAreaChanged,
            ),
          ],
        ),
      ),
      // The search ends while the host may be typing, so what it brings stands
      // under the form and moves nothing.
      if (candidates.isNotEmpty)
        CatchSection(
          title: l10n.hostOnboardingFoundTitle,
          footer: CatchText(
            l10n.hostOnboardingFoundLead,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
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
      if (searchError case final error?)
        CatchLocalizedErrorBanner(
          error,
          key: const ValueKey<String>('host-setup-search-error'),
          title: l10n.hostOnboardingSearchFailed,
          context: AppErrorContext.organizer,
          onRetry: onRetrySearch,
        ),
    ], lane: CatchPageBodySize.reading);
  }
}

enum _StartField { name, area }

final _limits = <Object, CatchFieldLimits>{
  _StartField.name:
      CatchContractConstraints.createOrganizerCallablePayloadName.limits,
  _StartField.area:
      CatchContractConstraints.createOrganizerCallablePayloadArea.limits,
};
