import 'package:catch_host_app/door/door_payment_payee_section.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A payment the server has recorded: what staff entered and its answer.
typedef RecordedDoorPayment = ({
  DoorPaymentEntry entry,
  DoorPaymentReceipt receipt,
});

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
  late final _amount = TextEditingController(
    text: _alreadyPaid || (widget.suggestedMinor ?? 0) <= 0
        ? ''
        : minorCurrencyAmountInputText(
            widget.suggestedMinor,
            currencyCode: widget.currency,
          ),
  );
  final _reference = TextEditingController();
  final _note = TextEditingController();
  var _method = DoorPaymentMethod.cash;
  var _checked = false;
  var _sending = false;
  Object? _error;

  bool get _alreadyPaid => (widget.paidMinor ?? 0) > 0;

  int? get _amountMinor {
    final minor = parseMajorCurrencyAmountToMinorUnits(
      _amount.text,
      currencyCode: widget.currency,
    );
    const limits = CatchContractConstraints
        .recordEventDoorPaymentCallablePayloadAmountMinor;
    if (minor == null) return null;
    return minor < limits.minimum! || minor > limits.maximum! ? null : minor;
  }

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _record() async {
    final amount = _amountMinor;
    final reference = _reference.text.trim();
    final transfer = _method == DoorPaymentMethod.localTransfer;
    if (amount == null || (transfer && reference.isEmpty)) {
      setState(() => _checked = true);
      return;
    }
    final note = _note.text.trim();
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
    final copy = catchFieldCopy(l10n);
    final rail = onlyTransferRailForCurrency(widget.currency);
    final error = _error;
    return CatchSheet.standard(
      key: const ValueKey<String>('door-payment-sheet'),
      title: l10n.doorPaymentTitle,
      subtitle: widget.guestName,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('door-payment-save'),
        role: CatchButtonEmphasis.commit,
        label: l10n.doorPaymentSave,
        status: _sending ? CatchButtonStatus.loading : CatchButtonStatus.idle,
        onPressed: _sending ? null : _record,
      ),
      child: CatchStack(
        children: [
          if (error != null)
            CatchNotice.inline(
              key: const ValueKey<String>('door-payment-error'),
              tone: CatchNoticeTone.danger,
              body: error is DoorPaymentAlreadyRecordedException
                  ? l10n.doorPaymentConflict
                  : appErrorMessage(
                      error,
                      l10n: l10n,
                      context: AppErrorContext.payments,
                    ),
            ),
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
          CatchChoiceInput<DoorPaymentMethod>.form(
            key: const ValueKey<String>('door-payment-method'),
            label: l10n.doorPaymentMethod,
            copy: copy.label,
            values: DoorPaymentMethod.values,
            itemLabelBuilder: (method) => switch (method) {
              DoorPaymentMethod.cash => l10n.doorPaymentCash,
              DoorPaymentMethod.localTransfer =>
                rail?.label ?? l10n.doorPaymentTransfer,
            },
            contract: CatchContractConstraints
                .recordEventDoorPaymentCallablePayloadMethod,
            contractValueBuilder: (method) => method.name,
            mode: CatchChipMode.single,
            selected: {_method},
            onChanged: _sending
                ? null
                : (selected) => setState(() => _method = selected.single),
          ),
          if (widget.payee case final payee?
              when _method == DoorPaymentMethod.localTransfer &&
                  payee.rail == rail)
            DoorPaymentPayeeSection(
              payee: payee,
              currency: widget.currency,
              amountMinor: _amountMinor,
            ),
          CatchFieldLanes.divided(
            children: [
              CatchField.input(
                key: const ValueKey<String>('door-payment-amount'),
                copy: copy,
                title: l10n.doorPaymentAmount,
                contract: CatchContractConstraints
                    .recordEventDoorPaymentCallablePayloadAmountMinor,
                controller: _amount,
                prefixText: currencyDefinitionForCode(widget.currency).symbol,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
                ],
                onChanged: (_) => setState(() {}),
                errorText: _checked && _amountMinor == null
                    ? l10n.doorPaymentAmountInvalid
                    : null,
              ),
              if (_method == DoorPaymentMethod.localTransfer)
                CatchField.input(
                  key: const ValueKey<String>('door-payment-reference'),
                  copy: copy,
                  title: rail?.referenceLabel ?? l10n.doorPaymentReference,
                  contractExemption:
                      'The contract allows none for cash; a transfer needs it.',
                  maxLength: CatchContractConstraints
                      .recordEventDoorPaymentCallablePayloadReference
                      .maxLength,
                  controller: _reference,
                  helperText: rail?.referenceHint,
                  onChanged: (_) => setState(() {}),
                  errorText: _checked && _reference.text.trim().isEmpty
                      ? l10n.doorPaymentReferenceMissing
                      : null,
                ),
              CatchField.input(
                key: const ValueKey<String>('door-payment-note'),
                copy: copy,
                title: l10n.doorPaymentNote,
                contract: CatchContractConstraints
                    .recordEventDoorPaymentCallablePayloadNote,
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
