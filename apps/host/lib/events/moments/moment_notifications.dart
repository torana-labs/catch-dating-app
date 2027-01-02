import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_l10n/l10n.dart';

/// The notifications a host can have sent, by the server's names. The others
/// it knows, such as a new match or a place on the waitlist, go out when
/// something happens, never by a host's rule.
enum MomentNotification {
  eventReminder('eventReminders'),
  eventUpdated('eventStatusUpdates'),
  organizerUpdate('organizerUpdates'),

  /// Goes with the reminders, as the server's own feedback message does.
  eventFeedback('eventReminders');

  const MomentNotification(this.setting);

  /// The guest's setting that turns it off, by the server's name.
  final String setting;

  static MomentNotification? fromName(String? name) => values.asNameMap()[name];

  /// What one about [scope] can be. A program has no page to rate, and no
  /// details of its own that change.
  static List<MomentNotification> forScope(OrganizerMomentScope scope) =>
      scope.kind == OrganizerMomentScopeKind.event
      ? values
      : const [eventReminder, organizerUpdate];

  String label(AppLocalizations l10n) => switch (this) {
    eventReminder => l10n.hostMomentNotificationReminder,
    eventUpdated => l10n.hostMomentNotificationChanged,
    organizerUpdate => l10n.hostMomentNotificationUpdate,
    eventFeedback => l10n.hostMomentNotificationFeedback,
  };

  /// That setting, as the guest reads it on their own settings page.
  String settingLabel(AppLocalizations l10n) => switch (this) {
    eventReminder ||
    eventFeedback => l10n.safetySettingsScreenTitleEventReminders,
    eventUpdated => l10n.safetySettingsScreenTitleEventChangesAndCancellations,
    organizerUpdate => l10n.safetySettingsScreenTitleOrganizerAnnouncements,
  };
}
