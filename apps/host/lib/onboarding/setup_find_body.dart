import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Setup step one, "Start your page": the page's name and where it runs.
/// When Catch found a page for the number, `HostSetupFoundBody` asks "Is
/// this you?" first; this shows when nothing was found or after "None of
/// these".
class HostSetupFindBody extends StatelessWidget {
  const HostSetupFindBody({
    super.key,
    required this.state,
    required this.cities,
    required this.onNameChanged,
    required this.onCityChanged,
    required this.onAreaChanged,
    this.searchError,
    this.onRetrySearch,
  });

  final HostSetupState state;

  /// The cities a host can start a page in.
  final List<CityOption> cities;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onCityChanged;
  final ValueChanged<String> onAreaChanged;

  /// Why the search for this person's page failed; they can still start one.
  final Object? searchError;
  final VoidCallback? onRetrySearch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody.sections([
      CatchText(l10n.hostOnboardingStartLead, tone: CatchTextTone.secondary),
      if (searchError case final error?)
        CatchLocalizedErrorBanner(
          error,
          key: const ValueKey<String>('host-setup-search-error'),
          title: l10n.hostOnboardingSearchFailed,
          context: AppErrorContext.organizer,
          onRetry: onRetrySearch,
        ),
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
