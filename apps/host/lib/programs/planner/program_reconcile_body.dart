import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_bill_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Money as the bill prints it, such as ₹1,26,000, or ₹1,999.50 when it is
/// not whole: rounding would hide a difference the check found.
String hostProgramMoney(int minor, String currency) =>
    NumberFormat.simpleCurrency(
      locale: moneyFormatLocale(Intl.getCurrentLocale(), currency),
      name: currency,
      decimalDigits:
          minor % currencyDefinitionForCode(currency).minorUnitFactor == 0
          ? 0
          : null,
    ).format(currencyMajorUnits(minor, currency));

/// The fields of a bill, as the page's form knows them.
enum HostProgramBillField { invoice, note }

final _limits = <Object, CatchFieldLimits>{
  HostProgramBillField.invoice: CatchContractConstraints
      .reconcileProgramVendorBillCallablePayloadInvoiceNumber
      .limits
      .whenGiven,
  HostProgramBillField.note: CatchContractConstraints
      .reconcileProgramVendorBillCallablePayloadNote
      .limits,
};

/// Checking a bill (RbProgReconcile): the car company and its invoice, three
/// totals, the lines to question with why and the note that goes with them,
/// then the lines that match. The trips the bill leaves out stand beside it.
/// With no bill yet, or a new one to check, it is the form that takes one. Its
/// buttons are the page's dock.
class HostProgramReconcileBody extends StatelessWidget {
  const HostProgramReconcileBody({
    super.key,
    required this.status,
    required this.view,
    required this.editing,
    required this.invoice,
    required this.lines,
    required this.note,
    required this.onInvoice,
    required this.onLines,
    required this.onNote,
    required this.onNewBill,
    required this.onRetry,
    this.linesError,
    this.noteError,
  });

  final HostProgramStatus status;
  final ProgramVendorBillView? view;

  /// Shows the form that takes a new bill.
  final bool editing;
  final String invoice;
  final String lines;
  final String note;
  final ValueChanged<String> onInvoice;
  final ValueChanged<String> onLines;
  final ValueChanged<String> onNote;
  final VoidCallback onNewBill;
  final VoidCallback onRetry;
  final String? linesError;
  final String? noteError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final view = this.view;
    return CatchFormScope(
      limits: _limits,
      child: CatchDataBody<ProgramVendorBillView>(
        data: switch (status) {
          HostProgramStatus.error => CatchData.failed(
            CatchErrorState(
              title: l10n.hostProgramPageErrorTitle,
              message: l10n.hostProgramErrorBody,
              retryLabel: l10n.hostProgramRetry,
              onRetry: onRetry,
            ),
          ),
          HostProgramStatus.ready when view != null => CatchData.ready(view),
          _ => const CatchData.loading(),
        },
        sample: _sample,
        sectionsBuilder: (view) {
          String money(int minor) => hostProgramMoney(minor, view.currency);
          final bill = editing ? null : view.bill;
          final questions = bill?.toQuestion ?? const <ProgramBillLine>[];
          final matching = [
            for (final line in bill?.lines ?? const <ProgramBillLine>[])
              if (!line.toQuestion) line,
          ];
          return [
            CatchStack(
              gap: CatchStackGap.g4,
              children: [
                CatchText(
                  bill?.invoiceNumber == null
                      ? view.vendorName
                      : l10n.hostProgramBillHeading(
                          vendor: view.vendorName,
                          invoice: bill!.invoiceNumber!,
                        ),
                  variant: CatchTextVariant.displaySm,
                ),
                CatchText(
                  bill == null
                      ? l10n.hostProgramBillRecordedSummary(
                          count: view.recordedTrips,
                          amount: money(view.recordedMinor),
                        )
                      : [
                          if (bill.receivedAt case final at?)
                            l10n.hostProgramBillReceived(
                              date: AppTimeFormatters.monthDay(at),
                            ),
                          l10n.hostProgramBillCounts(
                            billed: bill.lines.length,
                            recorded: bill.recordedTrips,
                          ),
                        ].join(' · '),
                  tone: CatchTextTone.secondary,
                ),
              ],
            ),
            if (bill == null)
              CatchSection(
                dividers: CatchSectionPlacement.none,
                children: [
                  CatchTextField(
                    key: const ValueKey<String>('host-bill-invoice'),
                    field: HostProgramBillField.invoice,
                    label: l10n.hostProgramBillInvoice,
                    optional: true,
                    value: invoice,
                    onChanged: onInvoice,
                  ),
                  CatchTextField.paragraph(
                    // No contract: the bill's lines are read out of this text.
                    key: const ValueKey<String>('host-bill-lines'),
                    label: l10n.hostProgramBillLines,
                    help: l10n.hostProgramBillLinesHelp,
                    error: linesError,
                    lines: 6,
                    value: lines,
                    onChanged: onLines,
                  ),
                ],
              )
            else ...[
              CatchMetricSection(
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
                  ),
                ],
              ),
              if (bill.status == ProgramBillStatus.approved)
                CatchNotice.inline(
                  tone: CatchNoticeTone.success,
                  body: l10n.hostProgramBillApproved(
                    amount: money(bill.approvedMinor ?? bill.recordedMinor),
                  ),
                ),
              CatchSection(
                title: l10n.hostProgramBillQuestionsTitle(
                  count: questions.length,
                ),
                empty: l10n.hostProgramBillQuestionsEmpty,
                children: [
                  for (final line in questions)
                    CatchFactRow(
                      key: ValueKey<String>('host-bill-${line.lineId}'),
                      label: _lineTitle(l10n, line),
                      value: hostProgramBillReason(
                        l10n,
                        line,
                        money(line.billedMinor),
                        switch (line.recordedMinor) {
                          final recorded? => money(recorded),
                          null => null,
                        },
                      ),
                    ),
                ],
              ),
              if (questions.isNotEmpty &&
                  bill.status != ProgramBillStatus.approved)
                CatchSection(
                  dividers: CatchSectionPlacement.none,
                  children: [
                    CatchTextField.paragraph(
                      key: const ValueKey<String>('host-bill-note'),
                      field: HostProgramBillField.note,
                      label: l10n.hostProgramBillNote(vendor: view.vendorName),
                      error: noteError,
                      value: note,
                      onChanged: onNote,
                    ),
                  ],
                ),
              if (matching.isNotEmpty)
                CatchSection(
                  title: l10n.hostProgramBillMatches,
                  children: [
                    for (final line in matching)
                      CatchFactRow(
                        key: ValueKey<String>('host-bill-${line.lineId}'),
                        label: _lineTitle(l10n, line),
                        value: money(line.billedMinor),
                      ),
                  ],
                ),
            ],
          ];
        },
        asideBuilder: (view) => [
          CatchSection(
            title: l10n.hostProgramBillUnbilled,
            empty: l10n.hostProgramBillUnbilledEmpty,
            children: [
              for (final trip in view.unbilled)
                CatchFactRow(
                  label: trip.destinationLabel ?? l10n.hostProgramBillTrip,
                  value: [
                    if (trip.departedAt case final at?)
                      AppTimeFormatters.dateTime(at),
                    if (trip.recordedMinor case final minor?)
                      hostProgramMoney(minor, view.currency),
                  ].join(' · '),
                ),
            ],
          ),
          if (!editing && view.bill != null)
            CatchSection(
              children: [
                CatchLinkRow(
                  key: const ValueKey<String>('host-bill-new'),
                  title: l10n.hostProgramBillNew,
                  onTap: onNewBill,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The shape of a checked bill while it loads, never shown as text.
final _sample = ProgramVendorBillView(
  programId: '',
  vendorId: '',
  vendorName: CatchSkeleton.sampleRecordTitle,
  currency: 'INR',
  recordedTrips: 4,
  recordedMinor: 1000000,
  unbilled: [],
  bill: ProgramVendorBill(
    invoiceNumber: null,
    receivedAt: null,
    status: ProgramBillStatus.questioned,
    note: null,
    billedMinor: 1000000,
    recordedMinor: 1000000,
    questionMinor: 100000,
    recordedTrips: 4,
    approvedMinor: null,
    revision: 0,
    lines: [
      for (final (id, check) in [
        ('1', ProgramBillCheck.noRate),
        ('2', ProgramBillCheck.matches),
        ('3', ProgramBillCheck.matches),
      ])
        ProgramBillLine(
          lineId: id,
          reference: CatchSkeleton.sampleRecordTitle,
          tripId: null,
          billedMinor: 200000,
          recordedMinor: 200000,
          check: check,
        ),
    ],
  ),
);

/// A line whose trip was found is that trip's; any other is what was typed.
String _lineTitle(AppLocalizations l10n, ProgramBillLine line) =>
    line.tripId == null
    ? line.reference
    : l10n.hostProgramBillTripNumber(number: line.reference);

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
