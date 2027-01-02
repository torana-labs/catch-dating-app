import 'package:catch_consumer_app/profile/widgets/profile_saved_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/account/settings_controller.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Which profile answers other guests see, on the same screen as the answers
/// (#2493, FIX-8). Organizers never see these answers, so the switches speak
/// only of guests. A switch shows its answer when on; the stored field is its
/// hide switch, so [SettingsPreference.patch] inverts it.
class ProfileAnswerVisibilitySection extends StatelessWidget {
  const ProfileAnswerVisibilitySection({
    super.key,
    required this.user,
    required this.saver,
  });

  final UserProfile user;
  final ProfileFieldSaver saver;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.safetySettingsScreenTitleProfileAnswers,
      children: [
        for (final (id, title, preference, shown) in [
          (
            'religion',
            l10n.safetySettingsScreenTitleProfileAnswerReligion,
            SettingsPreference.showReligion,
            !user.prefsHideReligion,
          ),
          (
            'relationshipGoal',
            l10n.safetySettingsScreenTitleProfileAnswerRelationshipGoal,
            SettingsPreference.showRelationshipGoal,
            !user.prefsHideRelationshipGoal,
          ),
          (
            'drinking',
            l10n.safetySettingsScreenTitleProfileAnswerDrinking,
            SettingsPreference.showDrinking,
            !user.prefsHideDrinking,
          ),
          (
            'smoking',
            l10n.safetySettingsScreenTitleProfileAnswerSmoking,
            SettingsPreference.showSmoking,
            !user.prefsHideSmoking,
          ),
          (
            'children',
            l10n.safetySettingsScreenTitleProfileAnswerChildren,
            SettingsPreference.showChildren,
            !user.prefsHideChildren,
          ),
        ])
          ProfileSavedRow<bool>(
            key: ValueKey<String>('profile-answer-visibility-$id'),
            value: shown,
            onSave: (shown) => saver.saveFields(preference.patch(shown)),
            builder: (_, saved) => CatchSettingRow(
              title: title,
              value: saved.value,
              onChanged: saved.pick,
            ),
          ),
        CatchText(
          l10n.safetySettingsScreenBodyProfileAnswers,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }
}
