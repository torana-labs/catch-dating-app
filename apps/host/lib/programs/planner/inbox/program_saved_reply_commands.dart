import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/widgets/program_saved_replies_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_saved_reply_sheet.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_inbox_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _random = Random.secure();

/// Opens the program's saved replies, live, to add, change or delete one.
Future<void> manageHostProgramSavedReplies(
  BuildContext context, {
  required String programId,
}) => showCatchBottomSheet<void>(
  context: context,
  builder: (_) => Consumer(
    builder: (context, ref, _) {
      final read = catchAsyncStateFromAsyncValue(
        ref.watch(programCannedRepliesProvider(programId)),
      );
      return HostProgramSavedRepliesSheet(
        replies: read.value?.value,
        error: read.error,
        onRetry: () =>
            ref.invalidate(programCannedRepliesStreamProvider(programId)),
        onOpen: (reply) =>
            unawaited(_edit(context, programId: programId, reply: reply)),
        onNew: (readyMade) => unawaited(
          _edit(context, programId: programId, readyMade: readyMade),
        ),
      );
    },
  ),
);

Future<void> _edit(
  BuildContext context, {
  required String programId,
  ProgramCannedReply? reply,
  (String, String)? readyMade,
}) {
  final commands = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(programInboxCommandsProvider);
  // Kept for as long as the sheet is open: trying a save again must name the
  // same reply and the same change.
  final opened = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final key = '$opened-${_random.nextInt(1 << 30).toRadixString(36)}';
  final id = reply?.cannedReplyId ?? 'reply-$key';
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => HostProgramSavedReplySheet(
      isNew: reply == null,
      label: reply?.label ?? readyMade?.$1 ?? '',
      variants:
          reply?.variants ??
          [
            if (readyMade case (_, final text))
              ProgramCannedReplyVariant(
                language: ProgramAssistantLanguage.en,
                text: text,
              ),
          ],
      onSave:
          ({
            required label,
            required variants,
            required archived,
            required attempt,
          }) => commands.upsertCannedReply(
            programId: programId,
            cannedReplyId: id,
            label: label,
            variants: variants,
            archived: archived,
            expectedRevision: reply?.revision ?? 0,
            requestId: 'saved-reply-$key-$attempt',
          ),
    ),
  );
}
