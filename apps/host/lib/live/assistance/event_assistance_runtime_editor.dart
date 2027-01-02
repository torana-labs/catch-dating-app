import 'package:catch_host_app/live/assistance/event_assistance_runtime_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_senders.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_runtime_repository.dart';
import 'package:catch_live/domain/event_assistance_runtime_result.dart';
import 'package:catch_live/domain/event_assistance_runtime_scope.dart';
import 'package:catch_live/domain/event_assistance_runtime_setting.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_runtime_editor.g.dart';

typedef AssistanceRuntimeEditorState =
    LiveDecisionState<
      AssistanceRuntimeSession,
      AssistanceRuntimeChange,
      AssistanceRuntimeResult
    >;
typedef AssistanceRuntimeForm =
    LiveDecisionForm<
      AssistanceRuntimeSession,
      AssistanceRuntimeChange,
      AssistanceRuntimeResult
    >;

extension AssistanceRuntimeDecision on AssistanceRuntimeForm {
  AssistanceRuntimeCommand? get decision => change?.command;
}

/// One event owns one pending automation decision across page refresh and sheet
/// closure.
@riverpod
class EventAssistanceRuntimeEditor extends _$EventAssistanceRuntimeEditor
    with LiveDecisions {
  @override
  AssistanceRuntimeEditorState build(EventAssistanceRuntimeScope scope) =>
      start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: runtimeReviewSessionChanged,
    other: 'Choose the reviewed automation settings.',
    stale: 'Reload the current automation settings.',
    nothingChosen: 'Review an automation decision before continuing.',
    nothingToRetry: 'There is no automation decision to retry.',
  );

  @override
  bool belongs(AssistanceRuntimeSession review) => review.view.scope == scope;

  @override
  ProviderBase<AsyncValue<Object?>> readOf(AssistanceRuntimeSession review) =>
      eventAssistanceRuntimeProvider(scope);

  void open(AssistanceRuntimeSession review) => openReview(review);

  @override
  Future<AssistanceRuntimeResult> send(AssistanceRuntimeChange change) =>
      ref.read(eventAssistanceRuntimeCommandsProvider).apply(change);

  @override
  void checkResult(
    AssistanceRuntimeSession review,
    AssistanceRuntimeChange change,
    AssistanceRuntimeResult result,
  ) => result.requireChange(change, actorUid: review.account.uid);

  @override
  void refreshReview(AssistanceRuntimeSession review) =>
      ref.read(eventAssistanceRuntimeProvider(scope).notifier).reload();

  void select(
    AssistanceRuntimeCommand? decision, {
    AssistanceRuntimeSenderDirectory? senders,
  }) => stage(
    (review) => decision == null
        ? null
        : review.view.prepareChange(
            requestId: newLiveWriteId('runtime:'),
            command: decision,
            reviewedSenders: decision is AssistanceRuntimeConfigure
                ? senders?.requireReview(review)
                : null,
          ),
  );
}
