import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/whole_phone_field.dart';
import 'package:catch_platform/phone/whole_phone_number.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Sends one WhatsApp test to the host's own phone: the number and Send,
/// which waits for a whole number. The number stays for a second try.
class OrganizerMessagingTestSection extends StatefulWidget {
  const OrganizerMessagingTestSection({
    super.key,
    required this.note,
    required this.sendLabel,
    required this.dialCode,
    required this.onSend,
    this.sending = false,
    this.error,
  });

  /// What the test is for at this point.
  final String note;
  final String sendLabel;

  /// Where a number starts from until the host picks another country.
  final String dialCode;
  final ValueChanged<String> onSend;
  final bool sending;

  /// Why the last test was not sent.
  final String? error;

  @override
  State<OrganizerMessagingTestSection> createState() =>
      _OrganizerMessagingTestSectionState();
}

class _OrganizerMessagingTestSectionState
    extends State<OrganizerMessagingTestSection> {
  String _phone = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready = _phone.isNotEmpty && emptyOrWholePhone(_phone);
    void send() => widget.onSend(_phone);
    return CatchStack(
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
          onDone: ready ? send : null,
        ),
        if (widget.error case final error?)
          CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
        CatchButton(
          key: const ValueKey<String>('organizer-messaging-test'),
          label: widget.sendLabel,
          variant: CatchButtonVariant.secondary,
          fullWidth: true,
          status: widget.sending
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          onPressed: ready ? send : null,
        ),
      ],
    );
  }
}
