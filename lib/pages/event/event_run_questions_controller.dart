import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/contexts/profiles/profiles.dart'
    show UpdateUserProfilePatch;
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_run_questions_controller.g.dart';

/// The easy pace a guest picks before their first run: four bands, each a
/// pace range in seconds per kilometre.
enum EventRunPace {
  chatty(420, 540),
  steady(360, 420),
  brisk(300, 360),
  quick(240, 300);

  const EventRunPace(this.minSecsPerKm, this.maxSecsPerKm);

  final int minSecsPerKm;
  final int maxSecsPerKm;

  /// The band holding the middle of a saved range, so a returning guest's
  /// earlier answer is picked again.
  static EventRunPace? forRange(int minSecsPerKm, int maxSecsPerKm) {
    final middle = (minSecsPerKm + maxSecsPerKm) ~/ 2;
    for (final pace in values) {
      if (middle >= pace.minSecsPerKm && middle < pace.maxSecsPerKm) {
        return pace;
      }
    }
    return null;
  }
}

/// Saves the running questions a run asks at booking, with the same profile
/// write as onboarding's run-preferences step: the answers stay on the
/// profile, so the next run is already filled in.
@riverpod
class EventRunQuestionsController extends _$EventRunQuestionsController {
  static final saveMutation = Mutation<void>();

  @override
  void build() {}

  Future<void> save({
    required UserProfile userProfile,
    required EventRunPace pace,
    required List<PreferredDistance> distances,
  }) {
    final running = userProfile.runningPreferences;
    return ref
        .read(userProfileRepositoryProvider)
        .updateUserProfile(
          uid: userProfile.uid,
          patch: UpdateUserProfilePatch(
            activityPreferences: userProfile.activityPreferences.copyWith(
              running: RunningPreferences(
                paceMinSecsPerKm: pace.minSecsPerKm,
                paceMaxSecsPerKm: pace.maxSecsPerKm,
                preferredDistances: distances,
                runningReasons: running.runningReasons,
                preferredRunTimes: running.preferredRunTimes,
                version: currentRunPreferencesVersion,
              ),
            ),
          ),
        );
  }
}
