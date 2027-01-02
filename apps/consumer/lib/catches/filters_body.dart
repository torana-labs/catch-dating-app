import 'package:catch_consumer_app/catches/filters_screen_state.dart';
import 'package:catch_consumer_app/catches/swipe_keys.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_about_step_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _FilterField { ages }

final _limits = {
  _FilterField.ages: CatchContractConstraints
      .updateUserProfilePatchMinAgePreference
      .upTo(CatchContractConstraints.updateUserProfilePatchMaxAgePreference),
};

/// Who someone sees after an event: an age range and the genders to show.
///
/// Every gender stays a separate choice, so a person can pick any mix of
/// them; the board's three-way switch would have lost non-binary and other.
class FiltersBody extends StatelessWidget {
  const FiltersBody({
    super.key,
    required this.data,
    required this.onAgeRangeChanged,
    required this.onGenderToggled,
  });

  final CatchData<FiltersBodyState> data;
  final ValueChanged<RangeValues> onAgeRangeChanged;
  final ValueChanged<Gender> onGenderToggled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFormScope(
      limits: _limits,
      child: CatchDataBody<FiltersBodyState>(
        data: data,
        sample: FiltersBodyState.sample,
        lane: CatchPageBodySize.reading,
        sectionsBuilder: (state) {
          final FiltersBodyState(:ageRange, :interestedIn) = state;
          return [
            CatchSection(
              title: l10n.swipesFiltersScreenTitleAge,
              children: [
                CatchStack(
                  children: [
                    CatchText(
                      l10n.swipesFiltersScreenVisiblecopyRoundFormatpreferredmatchage(
                        round: ageRange.start.round(),
                        formatPreferredMatchAge: formatPreferredMatchAge(
                          ageRange.end.round(),
                        ),
                      ),
                      variant: CatchTextVariant.sectionTitle,
                      numeric: true,
                    ),
                    CatchRangeInput(
                      key: SwipeKeys.ageRangeSlider,
                      field: _FilterField.ages,
                      min: minimumProfileAge.toDouble(),
                      max: preferredMatchAgeOpenEndedDisplayAge.toDouble(),
                      divisions:
                          preferredMatchAgeOpenEndedDisplayAge -
                          minimumProfileAge,
                      values: ageRange,
                      onChanged: onAgeRangeChanged,
                    ),
                  ],
                ),
              ],
            ),
            CatchSection(
              title: l10n.swipesFiltersScreenTitleShowMe,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchRail(
                  label: l10n.swipesFiltersScreenTitleShowMe,
                  wrap: CatchRailMode.always,
                  children: [
                    for (final gender in SetupAboutState.genderOrder)
                      CatchChip.selectable(
                        key: SwipeKeys.genderFilterChip(gender.name),
                        label: interestedInLabel(l10n, gender),
                        selected: interestedIn.contains(gender),
                        onChanged: (_) => onGenderToggled(gender),
                      ),
                  ],
                ),
              ],
            ),
            CatchText(
              l10n.swipesFiltersScreenNotePrivate,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ];
        },
      ),
    );
  }
}
