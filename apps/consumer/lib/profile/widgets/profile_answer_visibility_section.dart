import 'dart:async';

import 'package:catch_consumer_app/profile/widgets/inline_editor_save.dart';
import 'package:catch_dating_app/pages/account/settings_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Which profile answers other guests see, on the same screen as the answers
/// (#2493, FIX-8). Organizers never see these answers, so the switches speak
/// only of guests. A switch shows its answer when on; the stored field is its
/// hide switch, so [SettingsPreference.patch] inverts it.
class ProfileAnswerVisibilitySection extends StatefulWidget {
  const ProfileAnswerVisibilitySection({
    super.key,
    required this.user,
    required this.saver,
  });

  final UserProfile user;
  final ProfileFieldSaver saver;

  @override
  State<ProfileAnswerVisibilitySection> createState() =>
      _ProfileAnswerVisibilitySectionState();
}

class _ProfileAnswerVisibilitySectionState
    extends State<ProfileAnswerVisibilitySection>
    with InlineSaveState<ProfileAnswerVisibilitySection> {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final user = widget.user;
    final answers =
        <
          (
            String,
            CatchContractFieldConstraints,
            String,
            SettingsPreference,
            bool,
          )
        >[
          (
            'religion',
            CatchContractConstraints.updateUserProfilePatchPrefsHideReligion,
            l10n.safetySettingsScreenTitleProfileAnswerReligion,
            SettingsPreference.showReligion,
            !user.prefsHideReligion,
          ),
          (
            'relationshipGoal',
            CatchContractConstraints
                .updateUserProfilePatchPrefsHideRelationshipGoal,
            l10n.safetySettingsScreenTitleProfileAnswerRelationshipGoal,
            SettingsPreference.showRelationshipGoal,
            !user.prefsHideRelationshipGoal,
          ),
          (
            'drinking',
            CatchContractConstraints.updateUserProfilePatchPrefsHideDrinking,
            l10n.safetySettingsScreenTitleProfileAnswerDrinking,
            SettingsPreference.showDrinking,
            !user.prefsHideDrinking,
          ),
          (
            'smoking',
            CatchContractConstraints.updateUserProfilePatchPrefsHideSmoking,
            l10n.safetySettingsScreenTitleProfileAnswerSmoking,
            SettingsPreference.showSmoking,
            !user.prefsHideSmoking,
          ),
          (
            'children',
            CatchContractConstraints.updateUserProfilePatchPrefsHideChildren,
            l10n.safetySettingsScreenTitleProfileAnswerChildren,
            SettingsPreference.showChildren,
            !user.prefsHideChildren,
          ),
        ];
    final copy = catchFieldCopy(l10n);
    return CatchSection.fieldRows(
      title: l10n.safetySettingsScreenTitleProfileAnswers,
      children: [
        for (final (id, contract, title, preference, shown) in answers)
          CatchField.toggle(
            key: ValueKey<String>('profile-answer-visibility-$id'),
            copy: copy,
            title: title,
            contract: contract,
            value: shown,
            onChanged: isSaving
                ? null
                : (value) => unawaited(
                    saveWith(
                      () => widget.saver.saveFields(preference.patch(value)),
                    ),
                  ),
          ),
        ?buildSaveError(),
        CatchText(
          l10n.safetySettingsScreenBodyProfileAnswers,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }
}
