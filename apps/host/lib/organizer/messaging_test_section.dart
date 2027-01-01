import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/whole_phone_field.dart';
import 'package:catch_platform/phone/whole_phone_number.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Sends one WhatsApp test to the host's own phone: the number and Send.
/// Send waits for a whole number, which stays for a second try.
class OrganizerMessagingTestSection extends StatefulWidget {
  const OrganizerMessagingTestSection({
    super.key,
    required this.note,
    required this.sendLabel,
    required this.sending,
    required this.dialCode,
    required this.onSend,
  });

  /// What the test is for at this point.
  final String note;
  final String sendLabel;
  final bool sending;

  /// The organizer's country, where the number most likely is.
  final String dialCode;

  final ValueChanged<String> onSend;

  @override
  State<OrganizerMessagingTestSection> createState() =>
      _OrganizerMessagingTestSectionState();
}

class _OrganizerMessagingTestSectionState
    extends State<OrganizerMessagingTestSection> {
  String _phone = '';

  bool get _ready => _phone.isNotEmpty && emptyOrWholePhone(_phone);

  void _send() {
    if (_ready) widget.onSend(_phone);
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
          WholePhoneField(
            key: const ValueKey<String>('organizer-messaging-phone'),
            label: l10n.hostWhatsappTestPhone,
            help: l10n.hostWhatsappTestPhoneHelp,
            dialCode: widget.dialCode,
            phone: _phone,
            onChanged: (phone) => setState(() => _phone = phone),
            onDone: _send,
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
                onPressed: _ready ? _send : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
