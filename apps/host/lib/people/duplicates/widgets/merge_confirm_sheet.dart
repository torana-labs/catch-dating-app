import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_kernel/phone_display.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Confirms a merge: which record stays, what moves to it, the phone or
/// email differences the host is confirming, and that it can be undone. It
/// pops the id of the record to keep, or null when the host closes it.
class HostMergeConfirmSheet extends StatefulWidget {
  const HostMergeConfirmSheet({super.key, required this.pair});

  final HostContactMergeCandidate pair;

  @override
  State<HostMergeConfirmSheet> createState() => _HostMergeConfirmSheetState();
}

class _HostMergeConfirmSheetState extends State<HostMergeConfirmSheet> {
  late String _survivorId = hostDefaultSurvivorId(widget.pair);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final contacts = widget.pair.contacts;
    final survivor = contacts.firstWhere(
      (contact) => contact.contactId == _survivorId,
    );
    final source = contacts.firstWhere(
      (contact) => contact.contactId != _survivorId,
    );
    final conflicts = hostMergeConflicts(widget.pair);
    return CatchSheet.standard(
      title: l10n.hostPeopleMergeTitle,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-merge-confirm'),
        label: l10n.hostPeopleDuplicatesMerge,
        role: CatchButtonEmphasis.commit,
        onPressed: () => Navigator.of(context).pop(_survivorId),
      ),
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          // Two people with one name are told apart by their phone or email.
          CatchControlField(
            label: l10n.hostPeopleMergeKeep,
            child: CatchStack(
              gap: CatchStackGap.g8,
              align: CatchStackAlign.stretch,
              children: [
                for (final contact in contacts)
                  CatchChoiceTile(
                    key: ValueKey<String>(
                      'host-merge-keep-${contact.contactId}',
                    ),
                    variant: CatchChoiceTileVariant.row,
                    title: contact.displayName,
                    subtitle: switch (contact.phoneE164) {
                      final phone? => phoneForReading(phone),
                      null =>
                        contact.email ?? l10n.hostPeopleDuplicatesNoContact,
                    },
                    selected: contact.contactId == _survivorId,
                    contractExemption:
                        'Sent with the merge, by its own command.',
                    onTap: () =>
                        setState(() => _survivorId = contact.contactId),
                  ),
              ],
            ),
          ),
          CatchText(
            l10n.hostPeopleMergeMoves(
              source: source.displayName,
              survivor: survivor.displayName,
            ),
          ),
          if (conflicts.contains(HostMergeConflict.phone))
            CatchText(
              l10n.hostPeopleMergePhoneDiffers,
              tone: CatchTextTone.warning,
            ),
          if (conflicts.contains(HostMergeConflict.email))
            CatchText(
              l10n.hostPeopleMergeEmailDiffers,
              tone: CatchTextTone.warning,
            ),
          CatchText(
            l10n.hostPeopleMergeUndoHint(survivor: survivor.displayName),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        ],
      ),
    );
  }
}
