import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:flutter/foundation.dart';

/// Where Automatic messages is: still reading, showing the rules, or unable
/// to read them.
enum HostAutomationsStatus { loading, ready, error }

/// The organizer's automatic messages: whether WhatsApp is connected, the
/// rules grouped as the board groups them, and how many ran this month.
@immutable
class HostAutomationsState {
  const HostAutomationsState({
    required this.status,
    this.whatsappOn,
    this.aroundEvents = const <HostFormAutomationRule>[],
    this.keepingPeople = const <HostFormAutomationRule>[],
    this.sentThisMonth = 0,
    this.sentMore = false,
    this.error,
  });

  final HostAutomationsStatus status;

  /// A WhatsApp sender is connected and active; null while reading.
  final bool? whatsappOn;

  /// Rules that run on a night: someone came, or an application was let in.
  final List<HostFormAutomationRule> aroundEvents;

  /// Rules that run on form answers.
  final List<HostFormAutomationRule> keepingPeople;

  /// Messages the rules sent on WhatsApp this month, in the latest page of
  /// runs. The two built-in messages are not counted.
  final int sentThisMonth;

  /// More runs exist than the page read, so [sentThisMonth] is a floor.
  final bool sentMore;

  final Object? error;

  int get onCount =>
      [...aroundEvents, ...keepingPeople].where((rule) => rule.enabled).length;
}

/// Whether a rule runs around a night rather than on a form answer.
bool hostAutomationRunsAroundEvents(HostFormAutomationTrigger trigger) =>
    switch (trigger) {
      HostFormAutomationTrigger.eventAttended ||
      HostFormAutomationTrigger.applicationAccepted => true,
      HostFormAutomationTrigger.responseSubmitted ||
      HostFormAutomationTrigger.responseWithdrawn ||
      HostFormAutomationTrigger.answerMatches => false,
    };

/// The two messages Outmore sends around every event, which the organizer
/// only switches on or off. They are saved with the event defaults, so only
/// someone who may change events sees them.
@immutable
sealed class HostEventMessages {
  const HostEventMessages();
}

/// This person can't change events, or the defaults are not prepared yet.
class HostEventMessagesHidden extends HostEventMessages {
  const HostEventMessagesHidden();
}

class HostEventMessagesLoading extends HostEventMessages {
  const HostEventMessagesLoading();
}

class HostEventMessagesFailed extends HostEventMessages {
  const HostEventMessagesFailed();
}

class HostEventMessagesReady extends HostEventMessages {
  const HostEventMessagesReady(this.preferences);

  /// The defaults the switches change; both messages are off until set.
  final ManagerEventSetupPreferences preferences;

  bool get reminder => preferences.autoMessages?.arrival ?? false;
  bool get thanks => preferences.autoMessages?.thankYou ?? false;

  ManagerEventSetupPreferences withMessages({bool? reminder, bool? thanks}) =>
      preferences.copyWith(
        autoMessages: EventAutoMessages(
          thankYou: thanks ?? this.thanks,
          arrival: reminder ?? this.reminder,
        ),
      );
}
