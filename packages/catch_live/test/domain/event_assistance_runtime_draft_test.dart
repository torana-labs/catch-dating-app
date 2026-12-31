import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_assistance_runtime_draft.dart';
import 'package:catch_live/domain/event_assistance_runtime_setting.dart';
import 'package:catch_test_support/event_success/event_assistance_runtime_ui_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the server\'s ready senders are all a first save needs', () {
    final view = runtimeUiView('initial');
    final draft = AssistanceRuntimeDraft.fromView(view);
    final choices = view.senderSetup!.choices;
    expect(draft.expiresAt, view.eventEnd);
    expect(draft.responseDeadline, isNull);
    expect(draft.issueFor(view, choices), isNull);
    expect(draft.configurationFor(view, choices).routes.map((r) => r.route), [
      AssistanceMessageRoute.organizerEventWhatsapp,
      AssistanceMessageRoute.catchEventRcs,
      AssistanceMessageRoute.catchEventSms,
    ]);
    expect(draft.issueFor(view, []), AssistanceRuntimeDraftIssue.noSender);
    expect(() => draft.configurationFor(view, []), throwsStateError);
  });
  test('a save keeps limits and absent versus empty later choices', () {
    for (final empty in [true, false]) {
      final raw = (runtimeUiFixture('configured')['view']! as Map)
          .cast<String, Object?>();
      final record = raw['runtime']! as Map;
      final configuration = record['configuration']! as Map;
      configuration['maxEvaluations'] = 137;
      if (empty) (configuration['options']! as Map)['laterChoices'] = [];
      final view = AssistanceRuntimeView.fromJson(
        raw,
        expectedScope: runtimeUiScope(),
      );
      final draft = AssistanceRuntimeDraft.fromView(view);
      final output = draft.configurationFor(view, view.senderSetup!.choices);
      expect(output.deliveryPolicy.toJson(), draft.deliveryPolicy.toJson());
      expect(output.maxEvaluations, 137);
      expect(
        output.toJson()['options'],
        containsPair('responseDeadline', null),
      );
      expect(
        (output.toJson()['options']! as Map).containsKey('laterChoices'),
        empty,
      );
    }
  });
  test('event time bounds configuration', () {
    final view = runtimeUiView('initial');
    final choices = view.senderSetup!.choices;
    final draft = AssistanceRuntimeDraft.fromView(view);
    expect(
      draft.withExpiry(view.serverTime).issueFor(view, choices),
      AssistanceRuntimeDraftIssue.expiry,
    );
    expect(
      draft.withExpiry(view.eventEnd + 1).issueFor(view, choices),
      AssistanceRuntimeDraftIssue.expiry,
    );
    expect(
      draft.withDeadline(view.serverTime).issueFor(view, choices),
      AssistanceRuntimeDraftIssue.deadline,
    );
    expect(
      draft.withDeadline(view.eventEnd + 1).issueFor(view, choices),
      AssistanceRuntimeDraftIssue.deadline,
    );
    final changed = draft
        .withDeadline(view.eventEnd)
        .withDelivery(
          AssistanceDeliveryPolicy(
            maxAttempts: 4,
            maxAttemptsPerRoute: 2,
            minimumRetrySeconds: 10,
          ),
        );
    expect(
      changed.configurationFor(view, choices).responseDeadline,
      view.eventEnd,
    );
    expect(changed.withDeadline(null).responseDeadline, isNull);
  });
}
