import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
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
      format: programFormat(program.program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-messages-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: program.program?.title,
          title: l10n.hostProgramMessagesTitle,
          actions: [
            CatchIconAction.toolbar(
              key: const ValueKey<String>('host-programme-open-inbox'),
              icon: CatchIcons.conversations,
              tooltip: l10n.hostProgramInboxOpen,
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
          hotels: program.detail?.hotels ?? const [],
          onOpen: (message) => openHostProgramPage(
            context,
            programId,
            message.alert == null
                ? HostProgramPage.message
                : HostProgramPage.alert,
            id: message.momentId,
          ),
          onPlan: () =>
              openHostProgramPage(context, programId, HostProgramPage.message),
          onReadyMade: (message) => openHostProgramPage(
            context,
            programId,
            HostProgramPage.message,
            query: {
              'template': message.template.key,
              'function': ?message.function?.functionId,
            },
          ),
          onLateArrivals: () =>
              openHostProgramPage(context, programId, HostProgramPage.alert),
          now: ref.watch(appClockProvider).now(),
          repliesOpen: hostProgramRepliesOpen(
            program.program,
            ref.watch(appClockProvider).now(),
          ),
          program: program.program,
          onConfirmWhatsapp: (termsVersion) => ref
              .read(hostProgramPlannerCommandsProvider.notifier)
              .confirmWhatsapp(
                programId: programId,
                termsVersion: termsVersion,
              ),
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
