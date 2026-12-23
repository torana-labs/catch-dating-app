import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A payment the server has recorded: what staff entered and its answer.
typedef RecordedDoorPayment = ({
  DoorPaymentEntry entry,
  DoorPaymentReceipt receipt,
});

/// Recording cash or a transfer from one guest at the door: how they paid,
/// how much, and a transfer's reference. It stays open until the payment is
/// recorded, then pops a [RecordedDoorPayment]; a failed send keeps what
/// staff typed, to send again.
class DoorPaymentSheet extends StatefulWidget {
  const DoorPaymentSheet({
    super.key,
    required this.guest,
    required this.currency,
    required this.onRecord,
    this.suggestedMinor,
  });

  final HostDoorGuest guest;

  /// The event's currency, which the server requires.
  final String currency;

  /// What the guest's places cost, filled in to start with. Left out once
  /// the guest has a payment.
  final int? suggestedMinor;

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

  bool get _alreadyPaid => (widget.guest.paidMinor ?? 0) > 0;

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
      subtitle: widget.guest.name,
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
                  widget.guest.paidMinor!,
                  currencyCode: widget.guest.paidCurrency ?? widget.currency,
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
            mode: CatchChipMode.single,
            selected: {_method},
            onChanged: _sending
                ? null
                : (selected) => setState(() => _method = selected.single),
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
