import 'package:catch_consumer_app/catches/filters_screen_state.dart';
import 'package:catch_consumer_app/catches/swipe_keys.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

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
    return CatchDataBody<FiltersBodyState>(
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
                    minimumContract: CatchContractConstraints
                        .updateUserProfilePatchMinAgePreference,
                    maximumContract: CatchContractConstraints
                        .updateUserProfilePatchMaxAgePreference,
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
              Wrap(
                spacing: CatchSpacing.s2,
                runSpacing: CatchSpacing.s2,
                children: [
                  for (final gender in Gender.values)
                    CatchChip.selectable(
                      key: SwipeKeys.genderFilterChip(gender.name),
                      contract: CatchContractConstraints
                          .updateUserProfilePatchInterestedInGenders,
                      contractValue: gender.name,
                      label: gender.label,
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
    );
  }
}
