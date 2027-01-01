import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/data/event_edit_repository.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_requirements.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/phone_import_pile_store.dart';
import 'package:catch_programmes/domain/phone_import_pile.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_today_unfinished_controller.g.dart';

/// Work the host started and left, with what opens it again. Only this phone,
/// or the team's own drafts, know about it.
@immutable
sealed class HostTodayUnfinished {
  const HostTodayUnfinished();

  String get id;
  String get name;

  /// When it is for, once it has a day. The nearest comes first.
  DateTime? get day;
}

/// An event draft that is only on this phone.
class HostTodayPhoneDraft extends HostTodayUnfinished {
  /// A draft with counts of its own, which a test sets.
  @visibleForTesting
  const HostTodayPhoneDraft({
    required this.draft,
    required this.left,
    required this.total,
  });

  /// [draft] with what [organizer] still has to set before publishing it.
  HostTodayPhoneDraft.of(Organizer organizer, this.draft)
    : left = _needs(organizer, draft),
      total = _needsAtFirst(organizer, draft);

  final EventDraft draft;

  /// How many of the [total] things publishing needs are still to set.
  final int left;
  final int total;

  @override
  String get id => 'phone-${draft.id}';

  @override
  String get name => (draft.name ?? '').trim();

  @override
  DateTime? get day => DateTime.tryParse(draft.eventLocalDate ?? '');

  /// When it starts, once it has a day and a time.
  DateTime? get start => draft.eventLocalStartTime == null
      ? null
      : DateTime.tryParse(
          '${draft.eventLocalDate}T${draft.eventLocalStartTime}',
        );
}

/// An event saved for the team and not published yet.
class HostTodayEventDraft extends HostTodayUnfinished {
  const HostTodayEventDraft(this.item);

  final PrivateEventSetupInventoryItem item;

  @override
  String get id => 'event-${item.eventId}';

  @override
  String get name => item.name.trim();

  @override
  DateTime get day => DateTime.fromMillisecondsSinceEpoch(item.startTimeMillis);
}

/// Changes to a published event that are only on this phone.
class HostTodayEventEdit extends HostTodayUnfinished {
  const HostTodayEventEdit(this.edit);

  final EventEdit edit;

  @override
  String get id => 'edit-${edit.eventId}';

  @override
  String get name => (edit.before.name ?? '').trim();

  @override
  DateTime? get day => DateTime.tryParse(edit.before.eventLocalDate ?? '');
}

/// The drafts of one weekly event, which are published together.
class HostTodayWeeklyDates extends HostTodayUnfinished {
  const HostTodayWeeklyDates({required this.seriesId, required this.dates});

  final String seriesId;

  /// Soonest first; never empty.
  final List<PrivateEventSetupInventoryItem> dates;

  @override
  String get id => 'series-$seriesId';

  @override
  String get name => dates.first.name.trim();

  @override
  DateTime get day =>
      DateTime.fromMillisecondsSinceEpoch(dates.first.startTimeMillis);
}

/// Contacts picked for a wedding on this phone and not on its guest list yet.
class HostTodayPhoneContacts extends HostTodayUnfinished {
  const HostTodayPhoneContacts(this.pile);

  final PhoneImportPile pile;

  @override
  String get id => 'contacts-${pile.programId}';

  @override
  String get name => pile.weddingName;

  @override
  DateTime? get day => null;
}

/// What this host started for [organizer] and has not finished. Contacts
/// picked for a wedding lead, because only this row leads back to them. Then
/// the drafts on this phone, the ones saved for the team and changes to
/// published events that guests do not see yet, the nearest day
/// first and those without one after, last touched first.
///
/// It is a reminder, not a task, so a read that is missing or failed leaves
/// its drafts out; the Events tab says when drafts could not be read.
@riverpod
List<HostTodayUnfinished> hostTodayUnfinished(
  Ref ref, {
  required Organizer organizer,
  required DateTime day,
}) {
  final onPhone = catchAsyncStateFromAsyncValue(
    ref.watch(organizerEventDraftsProvider(organizerId: organizer.id)),
  ).value;
  final saved = catchAsyncStateFromAsyncValue(
    ref.watch(hostEventDraftsProvider(organizer.id, day)),
  ).value;
  final edits = catchAsyncStateFromAsyncValue(
    ref.watch(organizerEventEditsProvider(organizerId: organizer.id)),
  ).value;
  final account = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
  final piles = account == null
      ? null
      : catchAsyncStateFromAsyncValue(
          ref.watch(phoneImportPilesProvider(account)),
        ).value;
  final items = <HostTodayUnfinished>[
    for (final draft in onPhone ?? const <EventDraft>[])
      if (draft.onlyOnPhone) HostTodayPhoneDraft.of(organizer, draft),
    ..._savedDrafts(saved?.events ?? const <PrivateEventSetupInventoryItem>[]),
    for (final edit in edits?.values ?? const <EventEdit>[])
      // Once the event is over there is nothing left to change.
      if (!(DateTime.tryParse(
            edit.before.eventLocalDate ?? '',
          )?.isBefore(DateTime(day.year, day.month, day.day)) ??
          false))
        HostTodayEventEdit(edit),
  ];
  final dated = [
    for (final item in items)
      if (item.day != null) item,
  ]..sort((a, b) => a.day!.compareTo(b.day!));
  return List.unmodifiable([
    for (final pile in piles ?? const <PhoneImportPile>[])
      if (pile.organizerId == organizer.id && pile.left > 0)
        HostTodayPhoneContacts(pile),
    ...dated,
    for (final item in items)
      if (item.day == null) item,
  ]);
}

/// The team's drafts, with the dates of a weekly event as one.
List<HostTodayUnfinished> _savedDrafts(
  List<PrivateEventSetupInventoryItem> drafts,
) {
  final weekly = <String, List<PrivateEventSetupInventoryItem>>{};
  for (final item in drafts) {
    if (item.seriesId case final seriesId?) (weekly[seriesId] ??= []).add(item);
  }
  return [
    for (final item in drafts)
      if (item.seriesId == null) HostTodayEventDraft(item),
    for (final MapEntry(:key, :value) in weekly.entries)
      HostTodayWeeklyDates(
        seriesId: key,
        dates: value
          ..sort((a, b) => a.startTimeMillis.compareTo(b.startTimeMillis)),
      ),
  ];
}

int _needs(Organizer organizer, EventDraft draft) =>
    createNeeds(CreateFlowState(organizer: organizer, draft: draft)).length;

/// What an event of [draft]'s format needs before anything is set.
int _needsAtFirst(Organizer organizer, EventDraft draft) =>
    _needs(
      organizer,
      EventDraft(
        id: draft.id,
        organizerId: draft.organizerId,
        savedAt: draft.savedAt,
        activityKind: draft.activityKind,
      ),
    ) +
    (draft.activityKind == null ? 0 : 1);
