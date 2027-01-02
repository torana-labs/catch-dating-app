import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_setting_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_pending_settings.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_late_join_setting_repository.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_late_join_setting.dart';
import 'package:catch_live/domain/event_assistance_late_join_setting_result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_late_join_setting_editor.g.dart';

typedef LateJoinSettingEditorState =
    LiveDecisionState<
      LateJoinSettingSession,
      LateJoinSettingChange,
      LateJoinSettingResult
    >;
typedef LateJoinSettingForm =
    LiveDecisionForm<
      LateJoinSettingSession,
      LateJoinSettingChange,
      LateJoinSettingResult
    >;

/// One event or group owns one pending late arrival preference across page
/// refresh and sheet closure.
@riverpod
class EventAssistanceLateJoinSettingEditor
    extends _$EventAssistanceLateJoinSettingEditor
    with LiveDecisions {
  @override
  LateJoinSettingEditorState build(EventAssistanceGroupScope scope) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: settingReviewSessionChanged,
    other: 'Choose the reviewed late arrival settings.',
    stale: 'Reload the current late arrival settings.',
    nothingChosen: 'Review a late arrival preference before continuing.',
    nothingToRetry: 'There is no late arrival preference to retry.',
  );

  @override
  bool belongs(LateJoinSettingSession review) => review.view.scope == scope;

  @override
  AsyncValue<Object?> readOf(LateJoinSettingSession review) =>
      ref.read(eventAssistanceLateJoinSettingProvider(scope));

  @override
  Future<LateJoinSettingResult> send(LateJoinSettingChange change) =>
      ref.read(eventAssistanceLateJoinSettingCommandsProvider).apply(change);

  @override
  void checkResult(
    LateJoinSettingSession review,
    LateJoinSettingChange change,
    LateJoinSettingResult result,
  ) => result.requireChange(change, actorUid: review.account.uid);

  @override
  void readAgain(LateJoinSettingSession review) =>
      ref.read(eventAssistanceLateJoinSettingProvider(scope).notifier).reload();

  @override
  void holdInIndex(AuthenticatedSession account) => ref
      .read(eventAssistancePendingSettingsProvider.notifier)
      .retain(scope, account);

  @override
  void releaseFromIndex(AuthenticatedSession? account) => ref
      .read(eventAssistancePendingSettingsProvider.notifier)
      .release(scope, account);

  void select(LateJoinPreference? preference) => stage(
    (review) => preference == null
        ? null
        : review.view.prepareChange(
            requestId: newLiveWriteId('setting:'),
            preference: preference,
          ),
  );
}
