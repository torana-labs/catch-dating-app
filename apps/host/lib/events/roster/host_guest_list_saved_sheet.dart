import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What happened once the host saved a checked guest list: how many guests
/// were added and changed, and what to do about the ones left out.
class HostGuestListSavedSheet extends StatelessWidget {
  const HostGuestListSavedSheet({
    super.key,
    required this.fileName,
    required this.added,
    required this.changed,
    required this.leftOut,
  });

  final String fileName;
  final int added;
  final int changed;
  final int leftOut;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchText(
          l10n.hostsOperationalRosterImportSavedBody(
            created: added,
            updated: changed,
          ),
        ),
        if (leftOut > 0)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: l10n.hostsOperationalRosterImportSavedLeftOut(count: leftOut),
          ),
      ],
      title: l10n.hostsOperationalRosterImportSavedTitle,
      subtitle: fileName,
      secondary: CatchDockAction(
        label: l10n.hostsOperationalRosterImportResultDone,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}
