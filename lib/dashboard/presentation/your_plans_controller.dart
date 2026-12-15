import 'package:catch_dating_app/contexts/bookings/data/guest_event_cards_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/dashboard/presentation/your_plans_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'your_plans_controller.g.dart';

/// Your plans for [uid] as of [now].
///
/// Bookings and saves are listeners on the guest's own event cards. The
/// nights-out count is a quiet extra: while it loads or fails, the screen
/// shows without it.
@riverpod
YourPlansState yourPlansState(
  Ref ref, {
  required String uid,
  required DateTime now,
}) {
  final signedUp = catchAsyncStateFromAsyncValue(
    ref.watch(watchSignedUpEventCardsProvider(uid)),
  );
  final saved = catchAsyncStateFromAsyncValue(
    ref.watch(watchSavedEventCardsProvider(uid)),
  );
  final attended = catchAsyncStateFromAsyncValue(
    ref.watch(watchAttendedEventCardsProvider(uid)),
  );
  if (signedUp.hasError) return YourPlansState.error(signedUp.error!);
  if (saved.hasError) return YourPlansState.error(saved.error!);
  if (signedUp.isLoading || saved.isLoading) {
    return const YourPlansState.loading();
  }
  return buildYourPlansState(
    signedUp: signedUp.value ?? const <GuestEventCard>[],
    savedCards: saved.value ?? const <GuestEventCard>[],
    attended: attended.hasError ? null : attended.value,
    now: now,
  );
}
