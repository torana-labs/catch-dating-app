import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Setup step one, "Start your page": the page's name and where it runs.
/// When Catch found a page for the number, `HostSetupFoundBody` asks "Is
/// this you?" first; this shows when nothing was found or after "None of
/// these". While the search is out it draws the form's outline, and it says
/// no page was found only once the search has answered.
class HostSetupFindBody extends StatelessWidget {
  const HostSetupFindBody({
    super.key,
    required this.state,
    required this.cities,
    required this.onNameChanged,
    required this.onCityChanged,
    required this.onAreaChanged,
    this.searching = false,
    this.noneFound = false,
    this.searchError,
    this.onRetrySearch,
  });

  final HostSetupState state;

  /// The cities a host can start a page in.
  final List<CityOption> cities;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onCityChanged;
  final ValueChanged<String> onAreaChanged;

  /// The search for this person's page is still out.
  final bool searching;

  /// The search answered and none of what it found is this person's page.
  final bool noneFound;

  /// Why the search for this person's page failed; they can still start one.
  final Object? searchError;
  final VoidCallback? onRetrySearch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (searching) {
      return const CatchPageBody.screen(
        child: CatchSkeleton.page(CatchSkeletonBlock.form),
      );
    }
    final copy = catchFieldCopy(l10n);
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        if (searchError != null)
          CatchSection.failed(
            key: const ValueKey<String>('host-setup-search-error'),
            message: l10n.loadFailedYourPage,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetrySearch,
          )
        else if (noneFound)
          CatchText(
            l10n.emptySetupNoPageFoundTitle,
            tone: CatchTextTone.secondary,
          ),
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('host-setup-name'),
            copy: copy,
            title: l10n.hostOnboardingStartName,
            contract:
                CatchContractConstraints.createOrganizerCallablePayloadName,
            initialValue: state.name,
            placeholder: l10n.hostOnboardingStartNamePlaceholder,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: onNameChanged,
          ),
        ),
        CatchStack(
          children: [
            CatchText(
              l10n.hostOnboardingStartWhere,
              variant: CatchTextVariant.labelAction,
            ),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              wrap: true,
              children: [
                for (final city in cities)
                  CatchChip.choice(
                    key: ValueKey<String>(
                      'host-setup-city-${city.effectiveMarketId}',
                    ),
                    label: city.label,
                    selected: state.cityId == city.effectiveMarketId,
                    mode: CatchChipMode.single,
                    onPressed: () => onCityChanged(city.effectiveMarketId),
                  ),
              ],
            ),
            CatchFieldLanes.single(
              child: CatchField.input(
                key: const ValueKey<String>('host-setup-area'),
                copy: copy,
                title: l10n.hostOnboardingStartArea,
                contract:
                    CatchContractConstraints.createOrganizerCallablePayloadArea,
                initialValue: state.area,
                placeholder: l10n.hostOnboardingStartAreaPlaceholder,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onChanged: onAreaChanged,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
