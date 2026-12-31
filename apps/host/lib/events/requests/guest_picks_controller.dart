import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'guest_picks_controller.g.dart';

/// The Guests view's choices, which its dock under the page reads too.
@riverpod
class HostEventGuestPicksController extends _$HostEventGuestPicksController {
  @override
  HostEventGuestPicks build(String eventId) => const HostEventGuestPicks();

  void showList(HostEventGuestList list) =>
      state = HostEventGuestPicks(list: list, pile: state.pile);

  void showPile(HostPileFilter pile) =>
      state = HostEventGuestPicks(list: state.list, pile: pile);

  /// Picks exactly [uids]; null stops picking.
  void pick(Set<String>? uids) => state = HostEventGuestPicks(
    list: state.list,
    pile: state.pile,
    picked: uids,
  );

  void toggle(String uid) {
    final picked = state.picked ?? const {};
    pick(picked.contains(uid) ? picked.difference({uid}) : {...picked, uid});
  }
}
