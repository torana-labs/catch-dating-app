import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_bill_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Whole-unit money as the bill prints it, such as ₹1,26,000 for rupees.
String hostProgramMoney(int minor, String currency) =>
    NumberFormat.simpleCurrency(
      locale: moneyFormatLocale(Intl.getCurrentLocale(), currency),
      name: currency,
      decimalDigits: 0,
    ).format(currencyMajorUnits(minor, currency));

/// Checking a bill (RbProgReconcile) as a feed beside its aside. The main
/// column: the vendor and invoice, the bill lines against the recorded
/// trips and three totals, or the form that takes a new bill. The aside:
/// the lines to question, the note to the vendor, Send the questions and
/// Approve, and the recorded trips the bill leaves out.
class HostProgramReconcileBody extends StatelessWidget {
  const HostProgramReconcileBody({
    super.key,
    required this.status,
    required this.view,
    required this.editing,
    required this.invoiceController,
    required this.linesController,
    required this.noteController,
    required this.onCheck,
    required this.onNewBill,
    required this.onQuestion,
    required this.onApprove,
    required this.onRetry,
    this.busy = false,
    this.error,
  });

  final HostProgramStatus status;

  /// Why the bill could not be read.
  final Object? error;
  final ProgramVendorBillView? view;

  /// Shows the form that takes a new bill.
  final bool editing;
  final TextEditingController invoiceController;
  final TextEditingController linesController;
  final TextEditingController noteController;
  final VoidCallback onCheck;
  final VoidCallback onNewBill;
  final VoidCallback onQuestion;
  final VoidCallback onApprove;
  final VoidCallback onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final view = this.view;
    if (status != HostProgramStatus.ready || view == null) {
      return HostProgramStateBody(
        status: status,
        title: l10n.loadFailedTheCarBill,
        error: error,
        onRetry: onRetry,
      );
    }
    String money(int minor) => hostProgramMoney(minor, view.currency);
    final bill = editing ? null : view.bill;
    final main = bill == null
        ? _HostProgramBillForm(
            view: view,
            invoiceController: invoiceController,
            linesController: linesController,
            busy: busy,
            onCheck: onCheck,
          )
        : CatchStack(
            gap: CatchStackGap.g16,
            children: [
              CatchText(
                bill.invoiceNumber == null
                    ? view.vendorName
                    : l10n.hostProgramBillHeading(
                        vendor: view.vendorName,
                        invoice: bill.invoiceNumber!,
                      ),
                variant: CatchTextVariant.displaySm,
              ),
              CatchText(
                [
                  if (bill.receivedAt != null)
                    l10n.hostProgramBillReceived(
                      date: AppTimeFormatters.monthDay(bill.receivedAt!),
                    ),
                  l10n.hostProgramBillCounts(
                    billed: bill.lines.length,
                    recorded: bill.recordedTrips,
                  ),
                ].join(' · '),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              CatchSurface(
                block: CatchSurfaceBlock.floating,
                child: CatchTable(
                  label: l10n.hostProgramBillTable,
                  columns: [
                    CatchTableColumn(
                      label: l10n.hostProgramBillOnTheBill,
                      variant: CatchTableColumnVariant.title,
                      flex: 3,
                    ),
                    CatchTableColumn(
                      label: l10n.hostProgramBillBilled,
                      variant: CatchTableColumnVariant.number,
                    ),
                    CatchTableColumn(
                      label: l10n.hostProgramBillRecorded,
                      variant: CatchTableColumnVariant.number,
                    ),
                    CatchTableColumn(
                      label: l10n.hostProgramBillCheck,
                      variant: CatchTableColumnVariant.badge,
                    ),
                  ],
                  children: [
                    for (final line in bill.lines)
                      CatchTableRow.cells(
                        key: ValueKey<String>('host-bill-${line.lineId}'),
                        cells: [
                          CatchTableCell.title(
                            line.reference,
                            subtitle: line.tripId,
                          ),
                          CatchTableCell.text(money(line.billedMinor)),
                          CatchTableCell.text(
                            line.recordedMinor == null
                                ? '—'
                                : money(line.recordedMinor!),
                            tone: CatchTableCellTone.secondary,
                          ),
                          CatchTableCell.badge(
                            hostProgramBillBadge(l10n, line.check),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              CatchStack(
                direction: CatchStackDirection.row,
                equal: true,
                children: [
                  CatchMetricTile.stat(
                    label: l10n.hostProgramBillBilled,
                    value: money(bill.billedMinor),
                  ),
                  CatchMetricTile.stat(
                    label: l10n.hostProgramBillRecorded,
                    value: money(bill.recordedMinor),
                  ),
                  CatchMetricTile.stat(
                    label: l10n.hostProgramBillToQuestion,
                    value: money(bill.questionMinor),
                    note: bill.questionMinor == 0
                        ? null
                        : l10n.hostProgramBillToQuestionNote,
                    noteTone: CatchMetricTileTone.warning,
                  ),
                ],
              ),
            ],
          );
    final questions = bill?.toQuestion ?? const <ProgramBillLine>[];
    final aside = CatchStack(
      gap: CatchStackGap.g16,
      children: [
        if (bill != null) ...[
          CatchText(
            l10n.hostProgramBillQuestionsTitle(count: questions.length),
            variant: CatchTextVariant.titleBar,
          ),
          CatchSection(
            whenEmpty: CatchEmptyReason.allClear(
              title: l10n.emptyCarBillLinesTitle,
            ),
            children: [
              for (final line in questions)
                CatchIndexRow(
                  title: line.reference,
                  subtitle: hostProgramBillReason(
                    l10n,
                    line,
                    money(line.billedMinor),
                    line.recordedMinor == null
                        ? null
                        : money(line.recordedMinor!),
                  ),
                  marker: CatchIndexRowTone.warning,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
            ],
          ),
          // A note goes with the questions, so not without one.
          if (bill.status != ProgramBillStatus.approved &&
              questions.isNotEmpty) ...[
            CatchFieldLanes.single(
              child: CatchField.input(
                key: const ValueKey<String>('host-bill-note'),
                copy: catchFieldCopy(l10n),
                title: l10n.hostProgramBillNote(vendor: view.vendorName),
                contractExemption: 'Free-text note to a transport vendor.',
                controller: noteController,
                maxLines: 5,
                minLines: 3,
                maxLength: 1000,
              ),
            ),
            CatchButton(
              key: const ValueKey<String>('host-bill-question'),
              label: l10n.hostProgramBillSendQuestions(count: questions.length),
              leading: CatchIcon(CatchIcons.send),
              fullWidth: true,
              status: busy ? CatchButtonStatus.loading : CatchButtonStatus.idle,
              onPressed: busy ? null : onQuestion,
            ),
          ],
          if (bill.status != ProgramBillStatus.approved)
            CatchButton(
              key: const ValueKey<String>('host-bill-approve'),
              label: l10n.hostProgramBillApprove(
                amount: money(bill.recordedMinor),
              ),
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: busy ? null : onApprove,
            )
          else
            CatchNotice.inline(
              tone: CatchNoticeTone.success,
              icon: CatchIcons.check,
              body: l10n.hostProgramBillApproved(
                amount: money(bill.approvedMinor ?? bill.recordedMinor),
              ),
            ),
          CatchButton(
            key: const ValueKey<String>('host-bill-new'),
            label: l10n.hostProgramBillNew,
            variant: CatchButtonVariant.quiet,
            onPressed: busy ? null : onNewBill,
          ),
        ],
        CatchSection(
          title: l10n.hostProgramBillUnbilled,
          whenEmpty: CatchEmptyReason.allClear(
            title: l10n.emptyCarBillRecordedNotBilledTitle,
          ),
          children: [
            for (final trip in view.unbilled)
              CatchIndexRow(
                title: trip.destinationLabel ?? trip.tripId,
                subtitle: trip.departedAt == null
                    ? null
                    : AppTimeFormatters.dateTime(trip.departedAt!),
                end: CatchRowEnd.value(
                  trip.recordedMinor == null
                      ? null
                      : money(trip.recordedMinor!),
                ),
                onTap: null,
              ),
          ],
        ),
      ],
    );
    return CatchPageBody(
      child: CatchPaneLayout(
        pattern: CatchPaneLayoutMode.feed,
        children: [main, aside],
      ),
    );
  }
}

/// A new bill: the invoice number and the pasted lines, then Check.
class _HostProgramBillForm extends StatelessWidget {
  const _HostProgramBillForm({
    required this.view,
    required this.invoiceController,
    required this.linesController,
    required this.busy,
    required this.onCheck,
  });

  final ProgramVendorBillView view;
  final TextEditingController invoiceController;
  final TextEditingController linesController;
  final bool busy;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchText(view.vendorName, variant: CatchTextVariant.displaySm),
        CatchText(
          l10n.hostProgramBillRecordedSummary(
            count: view.recordedTrips,
            amount: hostProgramMoney(view.recordedMinor, view.currency),
          ),
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('host-bill-invoice'),
            copy: catchFieldCopy(l10n),
            title: l10n.hostProgramBillInvoice,
            contractExemption: 'Vendor invoice number.',
            controller: invoiceController,
            maxLength: 80,
          ),
        ),
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('host-bill-lines'),
            copy: catchFieldCopy(l10n),
            title: l10n.hostProgramBillLines,
            helperText: l10n.hostProgramBillLinesHelp,
            contractExemption: 'Pasted vendor bill lines.',
            controller: linesController,
            maxLines: 12,
            minLines: 6,
          ),
        ),
        CatchButton(
          key: const ValueKey<String>('host-bill-check'),
          label: l10n.hostProgramBillCheckButton,
          status: busy ? CatchButtonStatus.loading : CatchButtonStatus.idle,
          onPressed: busy ? null : onCheck,
        ),
      ],
    );
  }
}

/// A line's check as a badge.
CatchBadge hostProgramBillBadge(
  AppLocalizations l10n,
  ProgramBillCheck check,
) => switch (check) {
  ProgramBillCheck.matches => CatchBadge(
    label: l10n.hostProgramBillMatches,
    tone: CatchBadgeTone.success,
  ),
  ProgramBillCheck.amountDiffers => CatchBadge(
    label: l10n.hostProgramBillDiffers,
    tone: CatchBadgeTone.warning,
  ),
  ProgramBillCheck.noRate => CatchBadge(label: l10n.hostProgramBillNoRate),
  ProgramBillCheck.noTrip => CatchBadge(
    label: l10n.hostProgramBillNoTrip,
    tone: CatchBadgeTone.warning,
  ),
  ProgramBillCheck.voided => CatchBadge(
    label: l10n.hostProgramBillVoided,
    tone: CatchBadgeTone.warning,
  ),
  ProgramBillCheck.duplicate => CatchBadge(
    label: l10n.hostProgramBillDuplicate,
    tone: CatchBadgeTone.warning,
  ),
};

/// Why a line is questioned, in the vendor's terms.
String hostProgramBillReason(
  AppLocalizations l10n,
  ProgramBillLine line,
  String billed,
  String? recorded,
) => switch (line.check) {
  ProgramBillCheck.amountDiffers => l10n.hostProgramBillReasonDiffers(
    billed: billed,
    recorded: recorded ?? '—',
  ),
  ProgramBillCheck.noRate => l10n.hostProgramBillReasonNoRate(billed: billed),
  ProgramBillCheck.noTrip => l10n.hostProgramBillReasonNoTrip(billed: billed),
  ProgramBillCheck.voided => l10n.hostProgramBillReasonVoided(billed: billed),
  ProgramBillCheck.duplicate => l10n.hostProgramBillReasonDuplicate(
    billed: billed,
  ),
  ProgramBillCheck.matches => billed,
};
