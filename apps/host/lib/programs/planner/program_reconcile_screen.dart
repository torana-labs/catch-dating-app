import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_host_app/programs/planner/program_reconcile_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_bill_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _random = Random.secure();

/// Checking a bill (RbProgReconcile), from `reconcileProgramVendorBill`.
/// Check the bill stores pasted lines; Send the questions stores the note
/// and opens the share sheet so the planner sends it; Approve approves the
/// recorded total.
class HostProgramReconcileScreen extends ConsumerStatefulWidget {
  const HostProgramReconcileScreen({
    super.key,
    required this.programId,
    required this.vendorId,
  });

  final String programId;
  final String vendorId;

  @override
  ConsumerState<HostProgramReconcileScreen> createState() =>
      _HostProgramReconcileScreenState();
}

class _HostProgramReconcileScreenState
    extends ConsumerState<HostProgramReconcileScreen> {
  String _invoice = '';
  String _lines = '';

  /// What the planner wrote; null until then, and the stored note shows.
  String? _note;
  bool _editing = false;
  bool _linesMissing = false;
  bool _noteMissing = false;
  bool _failed = false;

  /// The step that is being saved.
  ProgramBillAction? _running;

  Future<bool> _run(
    ProgramVendorBillView view,
    ProgramBillAction action,
  ) async {
    if (_running != null) return false;
    final lines = action == ProgramBillAction.check
        ? ProgramBillLineInput.parse(_lines)
        : null;
    if (lines != null && lines.isEmpty) {
      setState(() => _linesMissing = true);
      return false;
    }
    final invoice = _invoice.trim();
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _running = action;
      _failed = false;
    });
    var ok = true;
    try {
      await ref
          .read(hostProgramPlannerCommandsProvider.notifier)
          .reconcileVendorBill(
            programId: widget.programId,
            vendorId: widget.vendorId,
            action: action,
            expectedRevision: view.bill?.revision ?? 0,
            requestId:
                'bill-${DateTime.now().microsecondsSinceEpoch}-'
                '${_random.nextInt(1 << 30)}',
            invoiceNumber: invoice.isEmpty ? null : invoice,
            lines: lines,
            note: action == ProgramBillAction.question ? _note?.trim() : null,
          );
    } on Object {
      ok = false;
    }
    container.invalidate(
      programVendorBillViewProvider(widget.programId, widget.vendorId),
    );
    if (!mounted) return ok;
    setState(() {
      _running = null;
      _failed = !ok;
      if (ok && action == ProgramBillAction.check) _editing = false;
    });
    return ok;
  }

  Future<void> _question(ProgramVendorBillView view) async {
    final l10n = context.l10n;
    final note = (_note ??= view.bill?.note ?? '').trim();
    if (note.isEmpty) {
      setState(() => _noteMissing = true);
      return;
    }
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final questions = view.bill?.toQuestion ?? const <ProgramBillLine>[];
    String money(int minor) => hostProgramMoney(minor, view.currency);
    final text = [
      note,
      '',
      for (final line in questions)
        '• ${line.reference}: ${money(line.billedMinor)}',
    ].join('\n');
    if (!await _run(view, ProgramBillAction.question) || !mounted) return;
    // provider-graph: ownership-widget-async:_HostProgramReconcileScreenState._question:await:externalShareControllerProvider.shareText watch CAT156 -- The bill is marked as questioned through the planner's commands first; then the phone's share sheet opens with the note. The screen keeps the typed note and that it was missing.
    await ref
        .read(externalShareControllerProvider)
        .shareText(
          text: text,
          subject: l10n.hostProgramBillShareSubject(vendor: view.vendorName),
          origin: origin,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(
        programVendorBillViewProvider(widget.programId, widget.vendorId),
      ),
    );
    final view = read.value?.value;
    final bill = _editing ? null : view?.bill;
    final questions = bill?.toQuestion.length ?? 0;
    final approve = bill == null
        ? null
        : CatchDockAction(
            key: const ValueKey<String>('host-bill-approve'),
            label: l10n.hostProgramBillApprove(
              amount: hostProgramMoney(bill.recordedMinor, view!.currency),
            ),
            loading: _running == ProgramBillAction.approve,
            onPressed: () => unawaited(_run(view, ProgramBillAction.approve)),
          );
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(widget.programId)),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-reconcile-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          title: l10n.hostProgramBillTitle,
        ),
        body: HostProgramReconcileBody(
          status: hostProgramStatusOf(read),
          view: view,
          editing: _editing,
          invoice: _invoice,
          lines: _lines,
          note: _note ?? view?.bill?.note ?? '',
          linesError: _linesMissing ? l10n.hostProgramBillLinesEmpty : null,
          noteError: _noteMissing ? l10n.hostProgramBillNoteEmpty : null,
          onInvoice: (value) => setState(() => _invoice = value),
          onLines: (value) => setState(() {
            _lines = value;
            _linesMissing = false;
          }),
          onNote: (value) => setState(() {
            _note = value;
            _noteMissing = false;
          }),
          onNewBill: () {
            if (_running != null) return;
            setState(() {
              _editing = true;
              _failed = false;
            });
          },
          onRetry: () => ref.invalidate(
            programVendorBillViewProvider(widget.programId, widget.vendorId),
          ),
        ),
        dock: view == null || bill?.status == ProgramBillStatus.approved
            ? null
            : CatchDock(
                header: _failed
                    ? CatchNotice.inline(
                        tone: CatchNoticeTone.danger,
                        body: l10n.hostProgramBillFailed,
                      )
                    : null,
                primary: bill == null
                    ? CatchDockAction(
                        key: const ValueKey<String>('host-bill-check'),
                        label: l10n.hostProgramBillCheckButton,
                        loading: _running == ProgramBillAction.check,
                        onPressed: () =>
                            unawaited(_run(view, ProgramBillAction.check)),
                      )
                    : questions == 0
                    ? approve!
                    : CatchDockAction(
                        key: const ValueKey<String>('host-bill-question'),
                        label: l10n.hostProgramBillSendQuestions(
                          count: questions,
                        ),
                        loading: _running == ProgramBillAction.question,
                        onPressed: () => unawaited(_question(view)),
                      ),
                secondary: bill != null
                    ? (questions == 0 ? null : approve)
                    : view.bill == null
                    ? null
                    : CatchDockAction(
                        key: const ValueKey<String>('host-bill-cancel'),
                        label: l10n.hostProgramCreateCancel,
                        onPressed: () => setState(() {
                          _editing = false;
                          _failed = false;
                        }),
                      ),
              ),
      ),
    );
  }
}
