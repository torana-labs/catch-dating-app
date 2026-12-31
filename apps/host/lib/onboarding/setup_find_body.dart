import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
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
    final copy = catchFieldCopy(l10n);
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchText(l10n.hostOnboardingStartLead, tone: CatchTextTone.secondary),
        if (searchError case final error?)
          CatchLocalizedErrorBanner(
            error,
            key: const ValueKey<String>('host-setup-search-error'),
            context: AppErrorContext.organizer,
            onRetry: onRetrySearch,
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
            CatchFieldLanes.single(
              child: CatchField<String>.select(
                key: const ValueKey<String>('host-setup-city'),
                copy: copy,
                title: l10n.hostsHostOrganizerProfileLabelCity,
                contractExemption: 'Market catalog id for createOrganizer.',
                values: [for (final city in cities) city.effectiveMarketId],
                itemLabelBuilder: (id) => cities
                    .firstWhere((city) => city.effectiveMarketId == id)
                    .label,
                value:
                    cities.any((city) => city.effectiveMarketId == state.cityId)
                    ? state.cityId
                    : null,
                helperText: l10n.hostOnboardingStartCityHelp,
                onChanged: (id) {
                  if (id != null) onCityChanged(id);
                },
              ),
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
