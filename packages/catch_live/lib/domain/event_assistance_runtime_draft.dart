import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_assistance_runtime_sender.dart';
import 'package:catch_live/domain/event_assistance_runtime_setting.dart';

enum AssistanceRuntimeDraftIssue { eventClosed, noSender, expiry, deadline }

/// A local proposal of timing and limits. Opening the form never grants
/// permission, and the server picks the senders.
final class AssistanceRuntimeDraft {
  AssistanceRuntimeDraft({
    required this.expiresAt,
    required this.responseDeadline,
    required this.deliveryPolicy,
    required this.maxEvaluations,
    required List<AssistanceLaterJoiningChoice>? laterChoices,
  }) : laterChoices = laterChoices == null
           ? null
           : List.unmodifiable(laterChoices);
  factory AssistanceRuntimeDraft.fromView(AssistanceRuntimeView view) {
    final saved = view.runtime?.configuration;
    return AssistanceRuntimeDraft(
      expiresAt: saved?.expiresAt ?? view.eventEnd,
      responseDeadline: saved?.responseDeadline,
      deliveryPolicy:
          saved?.deliveryPolicy ??
          AssistanceDeliveryPolicy(
            maxAttempts: 3,
            maxAttemptsPerRoute: 1,
            minimumRetrySeconds: 30,
          ),
      maxEvaluations: saved?.maxEvaluations ?? 1000,
      laterChoices: saved?.laterChoices,
    );
  }
  final int expiresAt;
  final int? responseDeadline;
  final AssistanceDeliveryPolicy deliveryPolicy;
  final int maxEvaluations;
  final List<AssistanceLaterJoiningChoice>? laterChoices;

  AssistanceRuntimeDraft withExpiry(int at) => _copy(expiresAt: at);
  AssistanceRuntimeDraft withDeadline(int? at) => AssistanceRuntimeDraft(
    expiresAt: expiresAt,
    responseDeadline: at,
    deliveryPolicy: deliveryPolicy,
    maxEvaluations: maxEvaluations,
    laterChoices: laterChoices,
  );
  AssistanceRuntimeDraft withDelivery(AssistanceDeliveryPolicy policy) =>
      _copy(deliveryPolicy: policy);
  AssistanceRuntimeDraft _copy({
    int? expiresAt,
    AssistanceDeliveryPolicy? deliveryPolicy,
  }) => AssistanceRuntimeDraft(
    expiresAt: expiresAt ?? this.expiresAt,
    responseDeadline: responseDeadline,
    deliveryPolicy: deliveryPolicy ?? this.deliveryPolicy,
    maxEvaluations: maxEvaluations,
    laterChoices: laterChoices,
  );

  List<AssistanceRuntimeSenderChoice> _senders(
    AssistanceRuntimeView view,
    List<AssistanceRuntimeSenderChoice> choices,
  ) => platformRuntimeSenders([
    for (final choice in choices)
      if (choice.scope == view.scope) choice,
  ], saved: view.runtime?.configuration?.routes ?? const []);

  AssistanceRuntimeDraftIssue? issueFor(
    AssistanceRuntimeView view,
    List<AssistanceRuntimeSenderChoice> choices,
  ) {
    if (!view.canConfigure) return AssistanceRuntimeDraftIssue.eventClosed;
    if (_senders(view, choices).isEmpty) {
      return AssistanceRuntimeDraftIssue.noSender;
    }
    if (expiresAt <= view.serverTime || expiresAt > view.eventEnd) {
      return AssistanceRuntimeDraftIssue.expiry;
    }
    if (responseDeadline != null &&
        (responseDeadline! <= view.serverTime ||
            responseDeadline! > expiresAt)) {
      return AssistanceRuntimeDraftIssue.deadline;
    }
    return null;
  }

  AssistanceRuntimeConfiguration configurationFor(
    AssistanceRuntimeView view,
    List<AssistanceRuntimeSenderChoice> choices,
  ) {
    if (issueFor(view, choices) != null) {
      throw StateError('Review the automation choices.');
    }
    return AssistanceRuntimeConfiguration(
      routes: [
        for (final sender in _senders(view, choices))
          AssistanceRuntimeRoute(
            route: sender.route,
            senderId: sender.senderId,
          ),
      ],
      responseDeadline: responseDeadline,
      deliveryPolicy: deliveryPolicy,
      expiresAt: expiresAt,
      maxEvaluations: maxEvaluations,
      laterChoices: laterChoices,
    );
  }
}
