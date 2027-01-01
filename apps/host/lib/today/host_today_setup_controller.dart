import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_insights/data/host_today_preference_repository.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/domain/host_today_preference.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_today_setup_controller.g.dart';

/// Whether this account hid the optional setup for this organizer on this
/// device.
@riverpod
Future<HostTodayPreference> hostTodaySetupPreference(
  Ref ref,
  HostTodayPreferenceScope scope,
) => ref.watch(hostTodayPreferenceRepositoryProvider).load(scope);

/// Whether the organizer has finished a practice event, as a listener.
@riverpod
Stream<bool> hostTodayPracticeDone(Ref ref, String organizerId) => ref
    .watch(eventRehearsalRepositoryProvider)
    .watchRehearsalCompletion(organizerId);

/// The optional setup the organizer still has to do, in the order it is
/// listed, or none once it is hidden. Today offers it and the Organizer tab
/// asks for the page, so hiding it hides both.
///
/// A step is offered only when the server says it is not done. While a read
/// is on its way, or when it failed, its step is left out: not knowing is no
/// reason to ask a host for work they may have done.
@riverpod
List<HostAttentionItem> hostTodaySetup(Ref ref, OrganizerTabRequest request) {
  T? known<T>(AsyncValue<T> read) {
    final state = catchAsyncStateFromAsyncValue(read);
    return state.isSettledData ? state.value : null;
  }

  final organizer = request.organizer;
  final scope = HostTodayPreferenceScope(
    accountId: request.uid,
    organizerId: organizer.id,
  );
  final preference = known(ref.watch(hostTodaySetupPreferenceProvider(scope)));
  if (preference == null || preference.skipped) return const [];
  // The directory only opens once its rows match the organizer's contacts,
  // so its zero is a count, not a gap.
  final people = known(ref.watch(hostCrmSummaryProvider(organizer.id)));
  final practiced = known(
    ref.watch(hostTodayPracticeDoneProvider(organizer.id)),
  );
  final member = ref.watch(organizerMemberProvider(request));
  final page = organizerPageStep(organizer);
  HostAttentionItem step(HostAttentionKind kind) => HostAttentionItem.onPhone(
    kind,
    sourceId: organizer.id,
    dueAt: ref.read(appClockProvider).now(),
  );
  return List<HostAttentionItem>.unmodifiable([
    if (people?.contactCount == 0) step(HostAttentionKind.firstPerson),
    if (practiced == false) step(HostAttentionKind.dressRehearsal),
    // Only the owner can turn the page on, so nobody else is asked to.
    if (page != null &&
        member.has(OrganizerPermission.page) &&
        (member.isOwner || page != OrganizerPageStep.show))
      step(HostAttentionKind.organizerPage),
  ]);
}

/// Hides the optional setup.
@riverpod
class HostTodaySetupController extends _$HostTodaySetupController {
  static final hideMutation = Mutation<void>();

  @override
  void build() {}

  Future<void> hide(HostTodayPreferenceScope scope) async {
    await ref
        .read(hostTodayPreferenceRepositoryProvider)
        .save(scope, const HostTodayPreference.skipped());
    if (ref.mounted) ref.invalidate(hostTodaySetupPreferenceProvider(scope));
  }
}
