import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_insights/data/host_today_preference_repository.dart';
import 'package:catch_insights/domain/host_today_preference.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_today_setup_controller.g.dart';

/// What Today offers a new host to set up, in the order it lists them.
///
/// Taking payments is not here: the app may not read whether a provider is
/// connected, and Needs you already asks for it once a paid event needs it.
enum HostTodaySetupStep {
  /// Add the first person to the organizer's People.
  people,

  /// Finish a practice event.
  practice,

  /// Put the organizer page on the web; its owner only.
  page,
}

/// Whether this account hid the setup steps for this organizer on this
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

/// The setup steps [organizer] still has to do, or none once they are hidden.
///
/// A step is offered only when the server says it is not done. While a read
/// is on its way, or when it failed, its step is left out: not knowing is no
/// reason to ask a host for work they may have done.
@riverpod
List<HostTodaySetupStep> hostTodaySetup(
  Ref ref, {
  required Organizer organizer,
  required String accountId,
}) {
  T? known<T>(AsyncValue<T> read) {
    final state = catchAsyncStateFromAsyncValue(read);
    return state.isSettledData ? state.value : null;
  }

  final scope = HostTodayPreferenceScope(
    accountId: accountId,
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
  final pageLive = organizer.publicPage?.isPublicWebsiteEnabled ?? false;
  return List<HostTodaySetupStep>.unmodifiable([
    if (people?.contactCount == 0) HostTodaySetupStep.people,
    if (practiced == false) HostTodaySetupStep.practice,
    if (!pageLive && organizer.isOwnedBy(accountId)) HostTodaySetupStep.page,
  ]);
}

/// Hides the setup steps.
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
