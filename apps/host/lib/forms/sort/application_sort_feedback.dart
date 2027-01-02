import 'dart:async';

import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/sort/application_sort_controller.dart';
import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_host_app/forms/sort/pile_failure_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Only the last move is on show, with its way back.
const _notice = 'host-sort-moved';

/// Moves applicants between piles. [name] is the person's when it is one.
/// Answers whether every move and note was saved.
Future<bool> moveHostApplications(
  BuildContext context, {
  required HostFormResponseListRequest request,
  required Map<String, HostApplicationPile?> piles,
  Map<String, HostApplicationNote> notes = const {},
  String? name,
}) {
  final provider = hostApplicationSortControllerProvider(request);
  final container = ProviderScope.containerOf(context, listen: false);
  return moveHostPeople(
    context,
    list: request,
    piles: piles,
    before: container.read(provider).pilesOf(piles.keys),
    // Read again when pressed: the page may have closed by then.
    move: (piles, {required bool undoing}) => container
        .read(provider.notifier)
        .move(piles, notes: undoing ? const {} : notes),
    name: name,
  );
}

/// Moves people between piles with [move], says so with a way back, and says
/// who someone else answered first. What failed stays on [list]'s page
/// (`HostPileFailureController`). [before] is where they are now. Answers
/// whether everything was saved.
Future<bool> moveHostPeople(
  BuildContext context, {
  required Object list,
  required Map<String, HostApplicationPile?> piles,
  required Map<String, HostApplicationPile?> before,
  required Future<Map<String, HostApplicationSortOutcome>> Function(
    Map<String, HostApplicationPile?> piles, {
    required bool undoing,
  })
  move,
  String? name,
}) async {
  final l10n = context.l10n;
  final container = ProviderScope.containerOf(context, listen: false);
  // Read again each time: the page may have closed while it saved.
  HostPileFailureController failures() =>
      container.read(hostPileFailureControllerProvider(list).notifier);
  void failed(Iterable<String> ids, Object error) {
    // They are back where they were, so there is nothing to undo.
    container
        .read(catchNoticeControllerProvider.notifier)
        .dismissByDedupeKey(_notice);
    failures().failed(ids, error);
  }

  failures().clear();
  final moved = before.entries.any((entry) => piles[entry.key] != entry.value);
  try {
    final saving = move(piles, undoing: false);
    if (moved) {
      showCatchNotice(
        context,
        hostSortMovedText(
          l10n,
          pile: piles.values.first,
          count: piles.length,
          name: name,
        ),
        dedupeKey: _notice,
        actionLabel: l10n.hostSortUndo,
        onAction: () => unawaited(_putBack(() => move(before, undoing: true))),
      );
    }
    final refused = await saving;
    if (refused.isEmpty) return true;
    final noteChanged = [
      for (final MapEntry(:key, :value) in refused.entries)
        if (value == HostApplicationSortOutcome.changed) key,
    ];
    if (noteChanged.isNotEmpty) {
      failed(noteChanged, HostApplicationSortOutcome.changed);
    } else if (context.mounted) {
      // They leave the list, so there is no row to say it over.
      showCatchNotice(
        context,
        l10n.hostSortAnswered(count: refused.length),
        dedupeKey: _notice,
        tone: CatchNoticeTone.warning,
      );
    }
    return false;
  } on Object catch (error) {
    failed(piles.keys, error);
    return false;
  }
}

/// Undo is best effort: the piles show where everyone ended up.
Future<void> _putBack(Future<void> Function() move) async {
  try {
    await move();
  } on Object {
    // The people it could not move are back where the list has them.
  }
}
