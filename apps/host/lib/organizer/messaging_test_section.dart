import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Sends one WhatsApp test to the host's own phone: the number and Send.
/// Spaces, dashes and brackets in a pasted number are dropped; Send waits
/// for a number with its country code. The number stays for a second try.
class OrganizerMessagingTestSection extends StatefulWidget {
  const OrganizerMessagingTestSection({
    super.key,
    required this.note,
    required this.sendLabel,
    required this.sending,
    required this.onSend,
  });

  /// What the test is for at this point.
  final String note;
  final String sendLabel;
  final bool sending;

  /// Null while another command runs.
  final ValueChanged<String>? onSend;

  @override
  State<OrganizerMessagingTestSection> createState() =>
      _OrganizerMessagingTestSectionState();
}

class _OrganizerMessagingTestSectionState
    extends State<OrganizerMessagingTestSection> {
  static final _punctuation = RegExp(r'[\s().-]');
  static final _e164 = RegExp(r'^\+[1-9][0-9]{7,14}$');

  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  String? get _number {
    final number = _phone.text.replaceAll(_punctuation, '');
    return _e164.hasMatch(number) ? number : null;
  }

  void _send() {
    final number = _number;
    if (number != null) widget.onSend?.call(number);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSurface(
      child: CatchStack(
        children: [
          CatchText(
            l10n.hostWhatsappSendTest,
            variant: CatchTextVariant.titleRow,
          ),
          CatchText(widget.note, variant: CatchTextVariant.bodySmall),
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('organizer-messaging-phone'),
              copy: catchFieldCopy(l10n),
              title: l10n.hostWhatsappTestPhone,
              contract: CatchContractConstraints
                  .sendOrganizerWhatsappTestCallablePayloadToE164,
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              placeholder: '+919876543210',
              helperText: l10n.hostWhatsappTestPhoneHelp,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _send(),
            ),
          ),
          CatchStack(
            direction: CatchStackDirection.row,
            wrap: true,
            children: [
              CatchButton(
                key: const ValueKey<String>('organizer-messaging-test'),
                label: widget.sendLabel,
                variant: CatchButtonVariant.secondary,
                size: CatchButtonSize.md,
                status: widget.sending
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: widget.onSend == null || _number == null
                    ? null
                    : _send,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
