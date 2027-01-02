import 'package:catch_account/account.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_follow_controller.g.dart';

/// **Pattern A: Action controller + static Mutations**
///
/// Owns follow actions from both the organizer list and detail screens.
/// The UI watches mutation state to show loading spinners and error banners.
@riverpod
class OrganizerFollowController extends _$OrganizerFollowController {
  static final joinMutation = Mutation<void>();
  static final leaveMutation = Mutation<void>();
  static final pushNotificationsMutation = Mutation<void>();

  final _pushWrites = WritesInTurn<void>();

  @override
  void build() {}

  Future<void> join(String organizerId) async {
    requireSignedInUid(ref, action: 'follow an organizer');
    final analytics = ref.read(appAnalyticsProvider);
    await ref.read(organizersRepositoryProvider).joinOrganizer(organizerId);
    analytics.logEvent(
      AnalyticsEvents.organizerFollowed,
      parameters: {AnalyticsParameters.organizerId: organizerId},
    );
  }

  Future<void> leave(String organizerId) async {
    requireSignedInUid(ref, action: 'unfollow an organizer');
    await ref.read(organizersRepositoryProvider).leaveOrganizer(organizerId);
  }

  Future<void> setPushNotifications({
    required String organizerId,
    required bool enabled,
  }) async {
    requireSignedInUid(ref, action: 'update organizer notifications');
    await _pushWrites.run(
      () => ref
          .read(organizersRepositoryProvider)
          .setOrganizerPushNotifications(
            organizerId: organizerId,
            enabled: enabled,
          ),
      action: (organizerId, enabled),
    );
  }
}
