import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

typedef EventAssistanceGroupGuest = ({String id, String name});

/// A compact entry to one guest's group action, shared by both runtimes. The
/// wording is the pace groups' unless the caller gives its own, and
/// [children] sit above the choice of a guest.
class EventAssistanceGroupRosterSection extends StatefulWidget {
  const EventAssistanceGroupRosterSection({
    super.key,
    required this.guests,
    required this.onReview,
    this.loading = false,
    this.error,
    this.onReload,
    this.title,
    this.body,
    this.emptyTitle,
    this.reviewLabel,
    this.children = const [],
  });
  final List<EventAssistanceGroupGuest> guests;
  final ValueChanged<String>? onReview;
  final bool loading;
  final Object? error;
  final VoidCallback? onReload;
  final String? title, body, emptyTitle, reviewLabel;
  final List<Widget> children;
  @override
  State<EventAssistanceGroupRosterSection> createState() =>
      _EventAssistanceGroupRosterSectionState();
}

class _EventAssistanceGroupRosterSectionState
    extends State<EventAssistanceGroupRosterSection> {
  String? _selectedId;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = widget.title ?? l10n.eventAssistanceGroupRosterTitle;
    if (widget.guests.isEmpty) {
      // Nobody to choose means nothing until the list has answered.
      if (widget.error != null) {
        return CatchSection.failed(
          title: title,
          message: l10n.loadFailedTheRoster,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: widget.onReload,
        );
      }
      if (widget.loading) return CatchSection.loading(title: title);
      return CatchSection(
        title: title,
        whenEmpty: CatchEmptyReason.fillsItself(
          title: widget.emptyTitle ?? l10n.emptyGroupsRosterTitle,
        ),
        children: const [],
      );
    }
    final selected = widget.guests
        .where((g) => g.id == _selectedId)
        .firstOrNull;
    return CatchSection(
      title: title,
      dividers: CatchSectionPlacement.none,
      children: [
        // The guests it already knows stay open to review.
        if (widget.error != null)
          CatchIndexRow(
            title: l10n.loadFailedTheRoster,
            titleMaxLines: 3,
            onTap: null,
            end: CatchRowEnd.action(
              label: l10n.sharedActionTryAgain,
              onPressed: widget.onReload,
            ),
          ),
        CatchStack(
          children: [
            CatchText(
              widget.body ?? l10n.eventAssistanceGroupRosterBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            ...widget.children,
            CatchFieldLanes.single(
              child: CatchField<String>.select(
                copy: catchFieldCopy(l10n),
                title: l10n.eventAssistanceGroupGuest,
                contractExemption:
                    'Local navigation selection. The selected guest scope is verified by the opened review before any write.',
                values: widget.guests.map((g) => g.id).toList(),
                value: selected?.id,
                itemLabelBuilder: (id) =>
                    widget.guests.firstWhere((g) => g.id == id).name,
                onChanged: (id) => setState(() => _selectedId = id),
              ),
            ),
            CatchButton(
              label: widget.reviewLabel ?? l10n.eventAssistanceGroupReview,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: selected == null || widget.onReview == null
                  ? null
                  : () => widget.onReview!(selected.id),
            ),
          ],
        ),
      ],
    );
  }
}
