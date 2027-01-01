import 'package:catch_consumer_app/onboarding/onboarding_form_keys.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_pages/onboarding/setup_preferences.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Setup step 3: the formats you'd go to, and when you're usually free.
///
/// Every pick is optional and only orders what the app shows first.
class SetupLikesStepBody extends ConsumerStatefulWidget {
  const SetupLikesStepBody({super.key, required this.frame});

  final SetupStepFrame frame;

  @override
  ConsumerState<SetupLikesStepBody> createState() => _SetupLikesStepBodyState();
}

class _SetupLikesStepBodyState extends ConsumerState<SetupLikesStepBody> {
  late Set<SetupFormat> _formats;
  late Set<SetupFreeTime> _freeTimes;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(onboardingControllerProvider).profileDraft;
    _formats = {...draft.formats};
    _freeTimes = {...draft.freeTimes};
  }

  List<SetupFormat> get _pickedFormats =>
      SetupFormat.values.where(_formats.contains).toList();

  List<SetupFreeTime> get _pickedFreeTimes =>
      SetupFreeTime.values.where(_freeTimes.contains).toList();

  void _toggleFormat(SetupFormat format) {
    setState(() {
      _formats = _formats.contains(format)
          ? ({..._formats}..remove(format))
          : {..._formats, format};
    });
    _keep();
  }

  void _toggleFreeTime(SetupFreeTime time) {
    setState(() {
      _freeTimes = _freeTimes.contains(time)
          ? ({..._freeTimes}..remove(time))
          : {..._freeTimes, time};
    });
    _keep();
  }

  void _keep() => ref
      .read(onboardingControllerProvider.notifier)
      .keepLikes(formats: _pickedFormats, freeTimes: _pickedFreeTimes);

  void _next() => ref
      .read(onboardingControllerProvider.notifier)
      .advanceToCity(formats: _pickedFormats, freeTimes: _pickedFreeTimes);

  void _skip() {
    ref.read(onboardingControllerProvider.notifier).advanceToCity();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SetupStepScreen(
      frame: widget.frame,
      dock: CatchDock(
        primary: CatchDockAction(
          key: OnboardingFormKeys.next,
          label: _formats.isEmpty
              ? l10n.onboardingSetupActionNext
              : l10n.onboardingSetupLikesActionNextPicked(
                  count: _formats.length,
                ),
          onPressed: _next,
        ),
        secondary: CatchDockAction(
          key: OnboardingFormKeys.skip,
          label: l10n.onboardingSetupActionSkip,
          onPressed: _skip,
        ),
      ),
      children: [
        // Two tiles a row on a phone, three once the column has the room.
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth < CatchLayout.maxContentWidth
                ? 2
                : 3;
            final formatRows = <List<SetupFormat>>[
              for (var i = 0; i < SetupFormat.values.length; i += columns)
                SetupFormat.values.skip(i).take(columns).toList(),
            ];
            return CatchStack(
              key: OnboardingFormKeys.formats,
              gap: CatchStackGap.g8,
              align: CatchStackAlign.stretch,
              children: [
                for (final row in formatRows)
                  CatchStack(
                    direction: CatchStackDirection.row,
                    gap: CatchStackGap.g8,
                    equal: true,
                    children: [
                      for (final format in row)
                        CatchChoiceTile(
                          variant: CatchChoiceTileVariant.tile,
                          icon: _formatIcon(format),
                          title: _formatLabel(l10n, format),
                          format: _formatColour(format),
                          contractExemption:
                              'Formats stay in the setup draft until a profile '
                              'field holds them.',
                          selected: _formats.contains(format),
                          onTap: () => _toggleFormat(format),
                        ),
                      // Empty shares keep a short last row at full width.
                      for (var gap = row.length; gap < columns; gap++)
                        const SizedBox.shrink(),
                    ],
                  ),
              ],
            );
          },
        ),
        CatchControlField(
          label: l10n.onboardingSetupLikesLabelFree,
          child: CatchStack(
            key: OnboardingFormKeys.freeTimes,
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g6,
            wrap: true,
            children: [
              for (final time in SetupFreeTime.values)
                CatchChip.choice(
                  label: _freeTimeLabel(l10n, time),
                  selected: _freeTimes.contains(time),
                  mode: CatchChipMode.multiple,
                  onPressed: () => _toggleFreeTime(time),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The event colour a picked tile fills with; workshops have none.
CatchFormat? _formatColour(SetupFormat format) => switch (format) {
  SetupFormat.quizzes => CatchFormat.games,
  SetupFormat.socialRuns => CatchFormat.run,
  SetupFormat.suppers => CatchFormat.dinner,
  SetupFormat.racketSports => CatchFormat.courts,
  SetupFormat.parties => CatchFormat.nightsOut,
  SetupFormat.workshops => null,
};

IconData _formatIcon(SetupFormat format) => switch (format) {
  SetupFormat.quizzes => CatchIcons.activityPubQuiz,
  SetupFormat.socialRuns => CatchIcons.activitySocialRun,
  SetupFormat.suppers => CatchIcons.activityDinner,
  SetupFormat.racketSports => CatchIcons.activityPadel,
  SetupFormat.parties => CatchIcons.activityBarCrawl,
  SetupFormat.workshops => CatchIcons.activityOpenActivity,
};

String _formatLabel(AppLocalizations l10n, SetupFormat format) =>
    switch (format) {
      SetupFormat.quizzes => l10n.onboardingSetupLikesFormatQuizzes,
      SetupFormat.socialRuns => l10n.onboardingSetupLikesFormatSocialRuns,
      SetupFormat.suppers => l10n.onboardingSetupLikesFormatSuppers,
      SetupFormat.racketSports => l10n.onboardingSetupLikesFormatRacketSports,
      SetupFormat.parties => l10n.onboardingSetupLikesFormatParties,
      SetupFormat.workshops => l10n.onboardingSetupLikesFormatWorkshops,
    };

String _freeTimeLabel(
  AppLocalizations l10n,
  SetupFreeTime time,
) => switch (time) {
  SetupFreeTime.weekdayEvenings => l10n.onboardingSetupLikesFreeWeekdayEvenings,
  SetupFreeTime.weekendMornings => l10n.onboardingSetupLikesFreeWeekendMornings,
  SetupFreeTime.weekendNights => l10n.onboardingSetupLikesFreeWeekendNights,
  SetupFreeTime.whenever => l10n.onboardingSetupLikesFreeWhenever,
};
