import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_host_app/create/edit/edit_event_change.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Your changes: each one beside what guests see now, who hears about it,
/// and Publish. Not yet keeps them where they are.
class EditEventReviewSheet extends StatelessWidget {
  const EditEventReviewSheet({
    super.key,
    required this.edit,
    required this.currencyCode,
    required this.booked,
    required this.waiting,
    required this.onPublish,
    required this.onNotYet,
  });

  final EventEdit edit;
  final String currencyCode;

  /// Who would hear: guests booked, and guests waiting for a place.
  final int booked;
  final int waiting;
  final VoidCallback onPublish;
  final VoidCallback onNotYet;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final changes = editEventChangesOf(l10n, edit, currencyCode: currencyCode);
    final people = booked + waiting;
    final told = people > 0 && changes.any((change) => change.field.guestsHear);
    return CatchSheet.standard(
      title: l10n.hostEditReviewTitle,
      subtitle: l10n.hostEditReviewBody,
      pinFooter: true,
      footer: CatchStack(
        gap: CatchStackGap.g8,
        children: [
          CatchButton(
            key: const ValueKey<String>('edit-event-publish'),
            label: l10n.hostEditPublish(count: changes.length),
            fullWidth: true,
            onPressed: onPublish,
          ),
          CatchButton(
            key: const ValueKey<String>('edit-event-not-yet'),
            label: l10n.hostEditNotYet,
            variant: CatchButtonVariant.quiet,
            fullWidth: true,
            onPressed: onNotYet,
          ),
        ],
      ),
      child: CatchStack(
        gap: CatchStackGap.g24,
        children: [
          CatchSection(
            children: [
              for (final change in changes)
                EditEventChangeRow(
                  change: change,
                  told: told && change.field.guestsHear,
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostEditHearsTitle,
            children: [
              CatchIndexRow(
                icon: told
                    ? CatchIcons.notifications
                    : CatchIcons.notificationsOff,
                title: told
                    ? l10n.hostEditHearsPeople(count: people)
                    : l10n.hostEditHearsNobody,
                body: told
                    ? l10n.hostEditHearsBody(booked: booked, waiting: waiting)
                    : people == 0
                    ? l10n.hostEditHearsNobodyBooked
                    : l10n.hostEditHearsNobodyBody,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One change: its name, the new value, and what it was. [told] marks one
/// that guests are messaged about.
class EditEventChangeRow extends StatelessWidget {
  const EditEventChangeRow({
    super.key,
    required this.change,
    this.told = false,
  });

  final EditEventChange change;
  final bool told;

  /// Long enough to tell two descriptions apart.
  static const _lines = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      key: ValueKey<String>('edit-event-change-${change.field.name}'),
      gap: CatchStackGap.g4,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          align: CatchStackAlign.center,
          children: [
            Expanded(
              child: CatchText(
                change.label,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ),
            if (told) CatchBadge(label: l10n.hostEditGuestsHear),
          ],
        ),
        CatchText(
          change.after,
          variant: CatchTextVariant.titleRow,
          maxLines: _lines,
        ),
        CatchText(
          l10n.hostEditChangeWas(before: change.before),
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
          maxLines: _lines,
        ),
      ],
    );
  }
}
