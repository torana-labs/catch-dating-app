import 'dart:math';

import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_formats/domain/event_run_settings.dart';
import 'package:catch_host_app/events/event_plan_state.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_commands_controller.g.dart';

/// The commands the event screens commit. Every one is an existing
/// command; none invalidates a read, since each screen reads through a
/// listener that delivers the result.
@riverpod
class HostEventCommands extends _$HostEventCommands {
  static final savePlanMutation = Mutation<void>();
  static final guestOptionsMutation = Mutation<void>();
  static final attendanceMutation = Mutation<void>();
  static final defaultsMutation = Mutation<void>();

  /// One line of guest option changes for each event.
  final _guestOptions = <String, WritesInTurn<void>>{};

  @override
  void build() {}

  /// Saves the night's options through the live guide's own plan save,
  /// fenced on the plan's last update. It is not a progressive event setup
  /// command: the plan lives beside the event, not in it.
  Future<void> savePlan(
    EventSuccessPlan plan,
    Map<HostEventPlanOption, bool> options,
  ) async {
    requireSignedInUid(ref, action: 'save the plan');
    await ref
        .read(eventSuccessRepositoryProvider)
        .savePlan(
          plan.copyWith(
            wingmanRequestsEnabled:
                options[HostEventPlanOption.introductions] ??
                plan.wingmanRequestsEnabled,
            contextualOpenersEnabled:
                options[HostEventPlanOption.openers] ??
                plan.contextualOpenersEnabled,
            compatibilityAffectsRanking:
                options[HostEventPlanOption.answersPair] ??
                plan.compatibilityAffectsRanking,
          ),
          expectedUpdatedAt: plan.updatedAt,
        );
  }

  /// Saves what guests get from the event by itself, apart from the plan:
  /// it can change after guests have booked. A change made while one is on its
  /// way waits for it, and holds what that one set.
  Future<void> saveGuestOptions({
    required String eventId,
    required Set<EventRunMessage> messages,
    required bool guestPhotos,
  }) async {
    requireSignedInUid(ref, action: 'change what guests get');
    await _guestOptions
        .putIfAbsent(eventId, WritesInTurn<void>.new)
        .run(
          () => ref
              .read(eventSuccessRepositoryProvider)
              .saveGuestOptions(
                eventId: eventId,
                messages: messages,
                guestPhotos: guestPhotos,
              ),
          action: (
            ([for (final message in messages) message.name]..sort()).join(' '),
            guestPhotos,
          ),
        );
  }

  /// Records whether a guest came, through the attendance outbox as the
  /// door does: an absolute state fenced on the attendee's revision, kept
  /// on the device until the server takes it.
  Future<void> setAttendance({
    required EventAttendee attendee,
    required bool came,
  }) async {
    final accountId = requireSignedInUid(ref, action: 'record attendance');
    await ref
        .read(hostAttendanceOutboxProvider)
        .enqueueAndAttempt(
          accountId: accountId,
          entry: HostAttendanceOutboxEntry(
            eventId: attendee.eventId,
            attendeeId: attendee.id,
            desiredCheckedIn: came,
            expectedRevision: attendee.attendanceRevision,
            clientOperationId: hostEventRequestId(),
            createdAt: DateTime.now(),
            status: HostAttendanceOutboxStatus.pending,
          ),
          offline: ref.read(isObviouslyOfflineProvider),
        );
  }
}

final _random = Random.secure();

/// A fresh idempotency key in the shape the setup commands accept.
String hostEventRequestId() {
  final suffix = List.generate(
    12,
    (_) => _random.nextInt(36).toRadixString(36),
  ).join();
  return 'host-${DateTime.now().microsecondsSinceEpoch}-$suffix';
}
