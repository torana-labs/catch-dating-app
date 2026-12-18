import 'package:catch_dating_app/contexts/programmes/data/program_planner_repository.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Planned messages (RbHostProgramMessages), read from
/// `organizerMomentViews` with the program scope. A row opens the
/// message; Plan another message opens a new one.
class HostProgramMessagesScreen extends ConsumerWidget {
  const HostProgramMessagesScreen({super.key, required this.programId});

  final String programId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final program = ref.watch(hostProgramControllerProvider(programId));
    final messages = catchAsyncStateFromAsyncValue(
      ref.watch(programPlannedMessagesProvider(programId)),
    );
    final read = hostProgramStatusOf(messages);
    final status =
        read == HostProgramStatus.error ||
            program.status == HostProgramStatus.error
        ? HostProgramStatus.error
        : (read == HostProgramStatus.ready &&
                  program.status == HostProgramStatus.ready
              ? HostProgramStatus.ready
              : HostProgramStatus.loading);
    return CatchRoot(
      format: CatchFormat.nightsOut,
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-messages-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: program.program?.title,
          title: l10n.hostProgramMessagesTitle,
          actions: [
            CatchIconAction(
              key: const ValueKey<String>('host-programme-open-inbox'),
              tooltip: l10n.hostProgramInboxOpen,
              size: GeneratedCatchSizeTokens.controlMd,
              child: CatchIcon(CatchIcons.conversations),
              onPressed: () => openHostProgramPage(
                context,
                programId,
                HostProgramPage.inbox,
              ),
            ),
          ],
        ),
        body: HostProgramMessagesBody(
          status: status,
          messages: messages.value,
          functions: program.functions,
          onOpen: (message) => openHostProgramPage(
            context,
            programId,
            HostProgramPage.message,
            id: message.momentId,
          ),
          onPlan: () =>
              openHostProgramPage(context, programId, HostProgramPage.message),
          onRetry: () {
            ref
                .read(hostProgramReadActionsProvider)
                .refresh(hostProgramReads(programId));
            ref.invalidate(programPlannedMessagesProvider(programId));
          },
        ),
      ),
    );
  }
}
