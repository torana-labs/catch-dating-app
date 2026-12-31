import 'dart:async';

import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/sort/application_sort_controller.dart';
import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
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
    piles: piles,
    before: container.read(provider).pilesOf(piles.keys),
    // Read again when pressed: the page may have closed by then.
    move: (piles, {required bool undoing}) => container
        .read(provider.notifier)
        .move(piles, notes: undoing ? const {} : notes),
    errorContext: AppErrorContext.applications,
    name: name,
  );
}

/// Moves people between piles with [move], says so with a way back, and says
/// who could not be moved. [before] is where they are now. Answers whether
/// everything was saved.
Future<bool> moveHostPeople(
  BuildContext context, {
  required Map<String, HostApplicationPile?> piles,
  required Map<String, HostApplicationPile?> before,
  required Future<Map<String, HostApplicationSortOutcome>> Function(
    Map<String, HostApplicationPile?> piles, {
    required bool undoing,
  })
  move,
  required AppErrorContext errorContext,
  String? name,
}) async {
  final l10n = context.l10n;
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
    if (context.mounted) {
      final noteChanged = refused.values.contains(
        HostApplicationSortOutcome.changed,
      );
      showCatchNotice(
        context,
        noteChanged
            ? l10n.hostSortNoteChanged
            : l10n.hostSortAnswered(count: refused.length),
        dedupeKey: _notice,
        tone: CatchNoticeTone.warning,
      );
    }
    return false;
  } on Object catch (error) {
    if (context.mounted) {
      showCatchNoticeError(
        context,
        error,
        errorContext: errorContext,
        dedupeKey: _notice,
      );
    }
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
