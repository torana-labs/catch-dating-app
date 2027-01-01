import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The words the server records, by version: one set for a wedding, one for
/// every other program.
String hostProgramWhatsappTerms(ProgramKind kind) =>
    kind == ProgramKind.wedding ? 'wedding-whatsapp-v1' : 'company-whatsapp-v1';

/// Asks the host once whether this program's guests agreed to hear from them
/// on WhatsApp. The page leaves it out once the program holds the answer.
class HostProgramWhatsappSection extends StatefulWidget {
  const HostProgramWhatsappSection({
    super.key,
    required this.kind,
    required this.onConfirm,
  });

  final ProgramKind kind;

  /// Stores the answer with the version of the words shown.
  final Future<void> Function(String termsVersion) onConfirm;

  @override
  State<HostProgramWhatsappSection> createState() =>
      _HostProgramWhatsappSectionState();
}

class _HostProgramWhatsappSectionState
    extends State<HostProgramWhatsappSection> {
  bool _saving = false;
  Object? _error;

  Future<void> _confirm() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_HostProgramWhatsappSectionState._confirm:await:widget.onConfirm watch CAT156 -- The planner's commands controller owns the write; this notice only holds its busy flag and its failure until the program's own read says it is stored.
      await widget.onConfirm(hostProgramWhatsappTerms(widget.kind));
      // Busy until the program's own read says so and the page leaves this out.
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wedding = widget.kind == ProgramKind.wedding;
    final error = _error;
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchNotice.inline(
          tone: CatchNoticeTone.warning,
          icon: CatchIcons.chat,
          title: wedding
              ? l10n.hostProgramWhatsappAskWedding
              : l10n.hostProgramWhatsappAskCompany,
          body: wedding
              ? l10n.hostProgramWhatsappAskWeddingBody
              : l10n.hostProgramWhatsappAskCompanyBody,
          actions: [
            CatchNoticeAction(
              key: const ValueKey<String>('host-programme-whatsapp-agreed'),
              label: l10n.hostProgramWhatsappAgreed,
              status: _saving
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: () => unawaited(_confirm()),
            ),
          ],
        ),
        if (error != null)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            icon: CatchIcons.error,
            body: appErrorMessage(writeFailure(error), l10n: l10n),
          ),
      ],
    );
  }
}
