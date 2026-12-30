import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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
    this.emptyLabel,
    this.reviewLabel,
    this.children = const [],
  });
  final List<EventAssistanceGroupGuest> guests;
  final ValueChanged<String>? onReview;
  final bool loading;
  final Object? error;
  final VoidCallback? onReload;
  final String? title, body, emptyLabel, reviewLabel;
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
    final selected = widget.guests
        .where((g) => g.id == _selectedId)
        .firstOrNull;
    final l10n = context.l10n;
    return CatchSection(
      title: widget.title ?? l10n.eventAssistanceGroupRosterTitle,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          children: [
            CatchText(
              widget.body ?? l10n.eventAssistanceGroupRosterBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (widget.error != null)
              CatchLocalizedErrorBanner(
                widget.error!,
                onRetry: widget.onReload,
              ),
            ...widget.children,
            if (widget.loading)
              const CatchLoadingIndicator()
            else if (widget.guests.isEmpty)
              CatchText(
                widget.emptyLabel ?? l10n.eventAssistanceGroupNoGuests,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              )
            else ...[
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
          ],
        ),
      ],
    );
  }
}
