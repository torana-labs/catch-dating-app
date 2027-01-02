import 'package:catch_host_app/door/door_payment_payee_section.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A payment the server has recorded: what staff entered and its answer.
typedef RecordedDoorPayment = ({
  DoorPaymentEntry entry,
  DoorPaymentReceipt receipt,
});

/// What staff type about a payment.
enum DoorPaymentField { amount, reference, note }

/// What each of them may hold. The server takes no reference for cash, and a
/// transfer needs one.
final doorPaymentFieldLimits = <DoorPaymentField, CatchFieldLimits>{
  DoorPaymentField.amount: CatchContractConstraints
      .recordEventDoorPaymentCallablePayloadAmountMinor
      .limits,
  DoorPaymentField.reference: CatchContractConstraints
      .recordEventDoorPaymentCallablePayloadReference
      .limits
      .needed,
  DoorPaymentField.note:
      CatchContractConstraints.recordEventDoorPaymentCallablePayloadNote.limits,
};

/// Opens [DoorPaymentSheet] for one guest, then says what was recorded, or
/// asks staff to check a reference that does not look like the method's own.
/// Returns null when staff closed it without recording.
Future<RecordedDoorPayment?> showDoorPaymentSheet(
  BuildContext context, {
  required String guestName,
  required String currency,
  required Future<DoorPaymentReceipt> Function(DoorPaymentEntry entry) onRecord,
  int? paidMinor,
  String? paidCurrency,
  int? suggestedMinor,
  DoorPayee? payee,
}) async {
  final recorded = await showCatchBottomSheet<RecordedDoorPayment>(
    context: context,
    // A swipe would close it without asking whether it may.
    enableDrag: false,
    builder: (context) => DoorPaymentSheet(
      guestName: guestName,
      currency: currency,
      paidMinor: paidMinor,
      paidCurrency: paidCurrency,
      suggestedMinor: suggestedMinor,
      payee: payee,
      onRecord: onRecord,
    ),
  );
  if (recorded == null || !context.mounted) return recorded;
  final (:entry, :receipt) = recorded;
  final amount = formatMinorCurrency(
    entry.amountMinor,
    currencyCode: entry.currency,
  );
  final l10n = context.l10n;
  showCatchNotice(
    context,
    receipt.referenceLooksRight
        ? l10n.doorPaymentRecorded(amount: amount, name: guestName)
        : l10n.doorPaymentCheckReference(amount: amount, name: guestName),
    tone: receipt.referenceLooksRight
        ? CatchNoticeTone.success
        : CatchNoticeTone.warning,
  );
  return recorded;
}

/// Recording cash or a transfer from one guest at the door: how they paid,
/// how much, and a transfer's reference. It stays open until the payment is
/// recorded, then pops a [RecordedDoorPayment]; a failed send keeps what
/// staff typed, to send again.
class DoorPaymentSheet extends StatefulWidget {
  const DoorPaymentSheet({
    super.key,
    required this.guestName,
    required this.currency,
    required this.onRecord,
    this.paidMinor,
    this.paidCurrency,
    this.suggestedMinor,
    this.payee,
  });

  final String guestName;

  /// The event's or program's currency, which the server requires.
  final String currency;

  /// What the guest has already paid, in [paidCurrency] or else [currency].
  final int? paidMinor;
  final String? paidCurrency;

  /// What the guest's places cost, filled in to start with. Left out once
  /// the guest has a payment.
  final int? suggestedMinor;

  /// Where a transfer goes, to show the guest; null when none is saved or
  /// this phone may not read it.
  final DoorPayee? payee;

  /// Sends the payment. The caller keeps one id for the sheet, so sending
  /// again after a lost answer records it once.
  final Future<DoorPaymentReceipt> Function(DoorPaymentEntry entry) onRecord;

  @override
  State<DoorPaymentSheet> createState() => _DoorPaymentSheetState();
}

class _DoorPaymentSheetState extends State<DoorPaymentSheet> {
  late int? _amountTyped = _alreadyPaid || (widget.suggestedMinor ?? 0) <= 0
      ? null
      : widget.suggestedMinor;
  var _reference = '';
  var _note = '';
  var _method = DoorPaymentMethod.cash;
  var _checked = false;
  var _sending = false;
  Object? _error;

  bool get _alreadyPaid => (widget.paidMinor ?? 0) > 0;

  /// What was typed, where the server takes it.
  int? get _amountMinor {
    final minor = _amountTyped;
    final limits = doorPaymentFieldLimits[DoorPaymentField.amount]!;
    return minor == null || minor < limits.min! || minor > limits.max!
        ? null
        : minor;
  }

  Future<void> _record() async {
    final amount = _amountMinor;
    final reference = _reference.trim();
    final transfer = _method == DoorPaymentMethod.localTransfer;
    if (amount == null || (transfer && reference.isEmpty)) {
      setState(() => _checked = true);
      return;
    }
    final note = _note.trim();
    final entry = DoorPaymentEntry(
      method: _method,
      amountMinor: amount,
      currency: widget.currency,
      reference: transfer ? reference : null,
      note: note.isEmpty ? null : note,
    );
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_DoorPaymentSheetState._record:await:widget.onRecord watch CAT156 -- The caller's DoorPaymentController sends the payment and keeps the operation id, so sending again records it once. The sheet holds only the typed form, its busy flag and the last failure, all of which end when it closes.
      final receipt = await widget.onRecord(entry);
      if (!mounted) return;
      Navigator.of(context).pop((entry: entry, receipt: receipt));
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rail = onlyTransferRailForCurrency(widget.currency);
    final error = _error;
    // Closed while it sends, nobody would hear that it failed: back and a tap
    // outside wait for the answer.
    return PopScope(
      canPop: !_sending,
      child: CatchFormScope(
        limits: doorPaymentFieldLimits,
        child: CatchSheet.sections(
          [
            if (_alreadyPaid)
              CatchNotice.inline(
                key: const ValueKey<String>('door-payment-already'),
                tone: CatchNoticeTone.warning,
                body: l10n.doorPaymentAlready(
                  amount: formatMinorCurrency(
                    widget.paidMinor!,
                    currencyCode: widget.paidCurrency ?? widget.currency,
                  ),
                ),
              ),
            CatchSection(
              children: [
                CatchControlField(
                  label: l10n.doorPaymentMethod,
                  child: CatchPageTabBar<DoorPaymentMethod>.segmented(
                    key: const ValueKey<String>('door-payment-method'),
                    label: l10n.doorPaymentMethod,
                    selected: _method,
                    options: [
                      CatchOption(
                        value: DoorPaymentMethod.cash,
                        label: l10n.doorPaymentCash,
                      ),
                      CatchOption(
                        value: DoorPaymentMethod.localTransfer,
                        label: rail?.label ?? l10n.doorPaymentTransfer,
                      ),
                    ],
                    onChanged: (method) => setState(() => _method = method),
                  ),
                ),
              ],
            ),
            if (widget.payee case final payee?
                when _method == DoorPaymentMethod.localTransfer &&
                    payee.rail == rail)
              DoorPaymentPayeeSection(
                payee: payee,
                currency: widget.currency,
                amountMinor: _amountMinor,
              ),
            // Its key keeps what is typed when the code above comes or goes.
            CatchSection(
              key: const ValueKey<String>('door-payment-fields'),
              children: [
                CatchMoneyField(
                  key: const ValueKey<String>('door-payment-amount'),
                  field: DoorPaymentField.amount,
                  label: l10n.doorPaymentAmount,
                  currency: fieldCurrency(widget.currency),
                  amount: _amountTyped,
                  onChanged: (amount) => setState(() => _amountTyped = amount),
                  error: _checked && _amountMinor == null
                      ? l10n.doorPaymentAmountInvalid
                      : null,
                ),
                if (_method == DoorPaymentMethod.localTransfer)
                  CatchTextField(
                    key: const ValueKey<String>('door-payment-reference'),
                    field: DoorPaymentField.reference,
                    label: rail?.referenceLabel ?? l10n.doorPaymentReference,
                    value: _reference,
                    help: rail?.referenceHint,
                    mode: CatchTextFieldMode.code,
                    onChanged: (text) => setState(() => _reference = text),
                    error: _checked && _reference.trim().isEmpty
                        ? l10n.doorPaymentReferenceMissing
                        : null,
                  ),
                CatchTextField.paragraph(
                  key: const ValueKey<String>('door-payment-note'),
                  field: DoorPaymentField.note,
                  label: l10n.doorPaymentNote,
                  value: _note,
                  optional: true,
                  onChanged: (text) => setState(() => _note = text),
                ),
              ],
            ),
          ],
          key: const ValueKey<String>('door-payment-sheet'),
          title: l10n.doorPaymentTitle,
          subtitle: widget.guestName,
          error: error == null
              ? null
              : error is DoorPaymentAlreadyRecordedException
              ? l10n.doorPaymentConflict
              : appErrorMessage(
                  error,
                  l10n: l10n,
                  context: AppErrorContext.payments,
                ),
          primary: CatchDockAction(
            key: const ValueKey<String>('door-payment-save'),
            label: l10n.doorPaymentSave,
            loading: _sending,
            onPressed: _record,
          ),
        ),
      ),
    );
  }
}
