import 'dart:async';

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_memory.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_organizer_selection_controller.g.dart';

/// The organizer the Host shell has selected for [uid].
///
/// Session lifetime: the selection survives branch changes while [uid] is
/// signed in, and starts over at sign-out or an account change. Each choice
/// is also remembered on the device ([HostOrganizerMemory]), and a new
/// session starts from it until the person chooses again.
@riverpod
class HostOrganizerSelection extends _$HostOrganizerSelection {
  var _chosen = false;

  @override
  String? build(String uid) {
    ref.retainForCurrentSession();
    final memory = ref.watch(hostOrganizerMemoryProvider);
    unawaited(
      memory.lastOrganizer(uid).then((remembered) {
        if (!ref.mounted || _chosen || remembered == null) return;
        state = remembered;
      }),
    );
    return null;
  }

  void select(String organizerId) {
    final normalized = organizerId.trim();
    if (normalized.isEmpty) return;
    _chosen = true;
    if (normalized == state) return;
    state = normalized;
    unawaited(ref.read(hostOrganizerMemoryProvider).remember(uid, normalized));
  }

  /// Holds the organizer the shell resolved on its own, such as the first
  /// one before any choice. It is not remembered, and a remembered choice
  /// that arrives later still wins.
  void adopt(String organizerId) {
    final normalized = organizerId.trim();
    if (normalized.isEmpty || normalized == state) return;
    state = normalized;
  }

  void clear() {
    if (state == null) return;
    state = null;
  }
}

Organizer? resolveSelectedHostOrganizer(
  List<Organizer> organizers, {
  String? selectedOrganizerId,
  String? preferredOrganizerId,
}) {
  if (organizers.isEmpty) return null;
  final preferredId = preferredOrganizerId?.trim();
  if (preferredId != null && preferredId.isNotEmpty) {
    final preferred = organizers
        .where((organizer) => organizer.id == preferredId)
        .firstOrNull;
    if (preferred != null) return preferred;
  }
  final selectedId = selectedOrganizerId?.trim();
  if (selectedId != null && selectedId.isNotEmpty) {
    final selected = organizers
        .where((organizer) => organizer.id == selectedId)
        .firstOrNull;
    if (selected != null) return selected;
  }
  return organizers.first;
}
