import 'package:catch_host_app/organizer/connection_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for the phone a WhatsApp test goes to. Null when the host closes it.
Future<String?> showOrganizerMessagingTestSheet(BuildContext context) =>
    showCatchBottomSheet<String>(
      context: context,
      builder: (_) => const OrganizerMessagingTestSheet(),
    );

/// One field and Send test. Spaces, dashes and brackets in a pasted number
/// are dropped; Send waits for a number with its country code.
class OrganizerMessagingTestSheet extends StatefulWidget {
  const OrganizerMessagingTestSheet({super.key});

  @override
  State<OrganizerMessagingTestSheet> createState() =>
      _OrganizerMessagingTestSheetState();
}

class _OrganizerMessagingTestSheetState
    extends State<OrganizerMessagingTestSheet> {
  static final _punctuation = RegExp(r'[\s().-]');
  static final _e164 = RegExp(r'^\+[1-9][0-9]{7,14}$');

  final _phone = TextEditingController();

  @override
  void initState() {
    super.initState();
    _phone.addListener(_changed);
  }

  @override
  void dispose() {
    _phone
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  String? get _number {
    final number = _phone.text.replaceAll(_punctuation, '');
    return _e164.hasMatch(number) ? number : null;
  }

  void _send() {
    final number = _number;
    if (number != null) Navigator.of(context).pop(number);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.standard(
      key: const ValueKey<String>('organizer-messaging-test-sheet'),
      title: l10n.hostWhatsappSendTest,
      subtitle: l10n.hostWhatsappTestSheetBody,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('organizer-messaging-test'),
        role: CatchButtonEmphasis.commit,
        label: l10n.hostWhatsappTestSubmit,
        onPressed: _number == null ? null : _send,
      ),
      child: CatchFieldLanes.single(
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
          onSubmitted: (_) => _send(),
        ),
      ),
    );
  }
}
