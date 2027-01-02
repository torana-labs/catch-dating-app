import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/planner/program_create_body.dart';
import 'package:catch_host_app/programs/program_create_controller.dart';
import 'package:catch_host_app/programs/program_create_state.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// A new program (RbProgCreate).
///
/// The kept create controller owns the draft, its validation, the request
/// id and the journal that recovers a lost response; Create the program
/// runs `createOrganizerProgram` through it, confirms the saved program
/// and opens its workspace.
class HostProgramCreateScreen extends ConsumerWidget {
  const HostProgramCreateScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
    final scope = uid == null
        ? null
        : (accountId: uid, organizerId: organizerId);
    final create = scope == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(programCreateProvider(scope)),
          );
    final topBar = CatchTopBar(
      variant: CatchTopBarVariant.tool,
      title: l10n.hostProgramCreateTitle,
      back: CatchTopBarBack(label: l10n.hostProgramCreateClose, close: true),
    );
    final ready = create?.value;
    if (scope == null || ready == null) {
      final error = create?.error;
      return CatchRoot(
        format: CatchFormat.nightsOut,
        child: CatchScreen(
          key: const ValueKey<String>('host-programme-create-screen'),
          topBar: topBar,
          body: CatchPageBody.screen(
            child: error == null
                ? const CatchLoadingIndicator()
                : CatchErrorState(
                    title: l10n.hostProgramErrorTitle,
                    message: l10n.hostProgramErrorBody,
                    retryLabel: l10n.hostProgramRetry,
                    onRetry: scope == null
                        ? null
                        : () => ref.invalidate(programCreateProvider(scope)),
                  ),
          ),
        ),
      );
    }
    final notifier = ref.read(programCreateProvider(scope).notifier);
    return HostProgramCreateForm(
      key: ValueKey<String>('host-programme-create-$uid-$organizerId'),
      view: ready,
      onEdit: notifier.edit,
      onSubmit: notifier.submit,
      topBar: topBar,
      now: ref.watch(appClockProvider).now(),
    );
  }
}

/// The form over one create transaction: it keeps the title field and the
/// day sheets, shows [view] and sends every change through [onEdit].
class HostProgramCreateForm extends StatefulWidget {
  const HostProgramCreateForm({
    super.key,
    required this.view,
    required this.onEdit,
    required this.onSubmit,
    required this.topBar,
    required this.now,
  });

  final ProgramCreateView view;
  final ValueChanged<ProgramCreateValues> onEdit;
  final Future<String?> Function() onSubmit;
  final CatchTopBar topBar;
  final DateTime now;

  @override
  State<HostProgramCreateForm> createState() => _HostProgramCreateFormState();
}

class _HostProgramCreateFormState extends State<HostProgramCreateForm> {
  late final _title = TextEditingController(text: widget.view.values.title);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDay(HostProgramCreateDay which) async {
    final values = widget.view.values;
    final l10n = context.l10n;
    final first = which == HostProgramCreateDay.first;
    final day = await showCatchBottomSheet<DateTime>(
      context: context,
      builder: (_) => HostProgramDaySheet(
        title: first
            ? l10n.hostProgramCreateFirstDay
            : l10n.hostProgramCreateLastDay,
        today: widget.now,
        value: first ? values.startsAt : values.endsAt ?? values.startsAt,
        min: first ? null : values.startsAt,
      ),
    );
    if (day == null || !mounted || widget.view.fieldsLocked) return;
    final current = widget.view.values;
    widget.onEdit(
      first
          ? current.copyWith(startsAt: day)
          : current.copyWith(
              endsAt: DateTime(day.year, day.month, day.day, 23, 59),
            ),
    );
  }

  Future<void> _submit() async {
    final id = await widget.onSubmit();
    if (!mounted || id == null) return;
    context.pushReplacementNamed(
      Routes.hostProgramWorkspaceScreen.name,
      pathParameters: {'programId': id},
    );
  }

  Future<void> _close() async {
    final view = widget.view;
    final values = view.values;
    final hasDraft =
        values.title.isNotEmpty ||
        values.kind != null ||
        values.startsAt != null ||
        values.endsAt != null;
    if (hasDraft && !view.confirmed && !view.actorChanged) {
      final l10n = context.l10n;
      final leave = await showCatchConfirmDialog(
        context: context,
        copy: catchDialogCopy(l10n),
        title: l10n.hostProgramCreateLeaveTitle,
        message: view.commandPending
            ? l10n.hostProgramCreateLeavePending
            : l10n.hostProgramCreateLeaveDraft,
        confirmLabel: l10n.hostProgramCreateLeave,
      );
      if (leave != true || !mounted) return;
    }
    hostWorkspaceBack(context, fallback: Routes.hostEventsScreen.path);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final view = widget.view;
    final error = view.actorChanged
        ? l10n.hostProgramCreateActorChanged
        : view.error == null
        ? null
        : appErrorMessage(
            view.error!,
            l10n: l10n,
            context: AppErrorContext.event,
          );
    // Leaving while it saves would hide whether it was saved.
    return PopScope(
      canPop: !view.saving,
      child: CatchRoot(
        format: CatchFormat.nightsOut,
        child: CatchScreen(
          key: const ValueKey<String>('host-programme-create-screen'),
          topBar: CatchTopBar(
            variant: widget.topBar.variant,
            title: widget.topBar.title,
            back: CatchTopBarBack(
              label: l10n.hostProgramCreateClose,
              close: true,
              onPressed: view.saving ? null : () => unawaited(_close()),
            ),
          ),
          dock: CatchDock(
            primary: CatchDockAction(
              label: l10n.hostProgramCreateSubmit,
              loading: view.saving,
              onPressed: view.saving || view.actorChanged
                  ? null
                  : () => unawaited(_submit()),
            ),
            secondary: CatchDockAction(
              label: l10n.hostProgramCreateCancel,
              onPressed: view.saving ? null : () => unawaited(_close()),
            ),
          ),
          body: HostProgramCreateBody(
            values: view.values,
            showErrors: view.showErrors,
            locked: view.fieldsLocked,
            titleField: _title,
            error: error,
            onKind: (kind) => widget.onEdit(view.values.copyWith(kind: kind)),
            onTitle: (title) =>
                widget.onEdit(view.values.copyWith(title: title)),
            onDay: (which) => unawaited(_pickDay(which)),
            onTimezone: (timezone) =>
                widget.onEdit(view.values.copyWith(timezone: timezone)),
          ),
        ),
      ),
    );
  }
}
