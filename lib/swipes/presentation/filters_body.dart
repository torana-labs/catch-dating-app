import 'package:catch_dating_app/contexts/profiles/domain/profile_validation.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/swipes/presentation/filters_screen_state.dart';
import 'package:catch_dating_app/swipes/presentation/swipe_keys.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';

void _ignoreAgeRange(RangeValues _) {}

void _ignoreGender(Gender _) {}

/// Who someone sees after an event: an age range and the genders to show.
///
/// Every gender stays a separate choice, so a person can pick any mix of
/// them; the board's three-way switch would have lost non-binary and other.
class FiltersBody extends StatelessWidget {
  const FiltersBody({
    super.key,
    required this.ageRange,
    required this.interestedIn,
    required this.saving,
    required this.onAgeRangeChanged,
    required this.onGenderToggled,
  }) : _loading = false;

  /// The real controls, as the loading shape.
  const FiltersBody.loading({super.key})
    : ageRange = const RangeValues(18, 40),
      interestedIn = const {},
      saving = true,
      onAgeRangeChanged = _ignoreAgeRange,
      onGenderToggled = _ignoreGender,
      _loading = true;

  FiltersBody.fromState({
    super.key,
    required FiltersBodyState state,
    required this.onAgeRangeChanged,
    required this.onGenderToggled,
  }) : ageRange = state.ageRange,
       interestedIn = state.interestedIn,
       saving = state.saving,
       _loading = false;

  final RangeValues ageRange;
  final Set<Gender> interestedIn;
  final bool saving;
  final ValueChanged<RangeValues> onAgeRangeChanged;
  final ValueChanged<Gender> onGenderToggled;
  final bool _loading;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final body = CatchPageBody.screen(
      lane: CatchPageBodySize.reading,
      children: [
        CatchSection(
          title: l10n.swipesFiltersScreenTitleAge,
          dividers: CatchSectionPlacement.none,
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
                  preferredMatchAgeOpenEndedDisplayAge - minimumProfileAge,
              values: ageRange,
              onChanged: saving ? null : onAgeRangeChanged,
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
                    enabled: !saving,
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
      ],
    );
    return _loading ? CatchSkeleton.content(child: body) : body;
  }
}
