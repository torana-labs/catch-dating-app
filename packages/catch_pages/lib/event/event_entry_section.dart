// architecture: provider-free
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A guest's pair or team, on events where people can come as one:
/// join the one from a link, start one, or do nothing and be placed.
class EventEntrySection extends StatefulWidget {
  const EventEntrySection({
    super.key,
    required this.view,
    required this.invited,
    required this.failed,
    required this.pending,
    required this.onRetry,
    required this.onStart,
    required this.onJoin,
    required this.onLeave,
    required this.onShare,
    this.error,
    this.shareFailed = false,
  });

  /// Null until it is read.
  final EventEntryView? view;

  /// Whether a link brought the guest here. Without one nobody asked about a
  /// team, and the event may not have any, so loading and failing stay quiet.
  final bool invited;
  final bool failed;
  final bool pending;
  final VoidCallback onRetry;
  final VoidCallback onStart;
  final ValueChanged<String> onJoin;
  final VoidCallback onLeave;

  /// Takes the row's context, so the share sheet anchors to it.
  final void Function(BuildContext anchor, EventEntryMine mine) onShare;

  /// Why starting, joining or leaving did not go through.
  final Object? error;

  /// The phone's share sheet did not open; said over Share.
  final bool shareFailed;

  /// Whether there is anything to say: the event takes pairs or teams, and the
  /// guest holds a place or came from a link.
  static bool says(EventEntryView? view, {required bool invited}) =>
      view == null
      ? invited
      : view.kind != EventEntryKind.person &&
            (view.holdsPlace || view.invited != null);

  @override
  State<EventEntrySection> createState() => _EventEntrySectionState();
}

enum _Change { start, join, leave }

class _EventEntrySectionState extends State<EventEntrySection> {
  /// What was pressed last: while it is on its way, only its button changes.
  _Change? _pressed;

  bool _runs(_Change change) => widget.pending && _pressed == change;

  /// One change at a time, and the others look it: a guest is in one team, so
  /// what they can do next depends on it.
  VoidCallback? _press(_Change change, VoidCallback action) => widget.pending
      ? null
      : () {
          setState(() => _pressed = change);
          action();
        };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final view = widget.view;
    final invited = widget.invited;
    if (!EventEntrySection.says(view, invited: invited)) {
      return const SizedBox.shrink();
    }
    if (view == null) {
      return CatchSection(
        title: l10n.eventEntryTeamTitle,
        children: [
          if (widget.failed)
            CatchTaskRow.action(
              title: l10n.eventEntryUnavailableTitle,
              support: l10n.eventEntryUnavailableBody,
              action: CatchRowEndAction(
                label: l10n.eventPageChatRetry,
                onPressed: widget.onRetry,
              ),
            )
          else
            CatchFactRow(label: l10n.eventEntryLoading, value: null),
        ],
      );
    }
    final pair = view.kind == EventEntryKind.pair;
    final mine = view.mine;
    final invite = view.invited;
    final title = pair ? l10n.eventEntryPairTitle : l10n.eventEntryTeamTitle;
    final failure = switch (widget.error) {
      final error? => CatchLocalizedErrorBanner(
        error,
        context: AppErrorContext.event,
      ),
      null => null,
    };
    if (!view.holdsPlace && invite != null) {
      return CatchSection(
        title: title,
        children: [
          CatchFactRow(label: invite.name, value: l10n.eventEntryInvitedFirst),
        ],
      );
    }
    if (mine != null) {
      return CatchSection(
        title: title,
        children: [
          ?failure,
          CatchFactRow(
            label: mine.name,
            value: mine.memberNames.join(', '),
            action: !view.open
                ? null
                : CatchRowEndAction(
                    label: l10n.eventEntryLeave,
                    semanticLabel: l10n.eventEntryLeaveNamed(name: mine.name),
                    onPressed: _press(_Change.leave, widget.onLeave),
                  ),
          ),
          if (view.open && mine.openPlaces > 0) ...[
            if (widget.shareFailed)
              CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                body: l10n.coreCatchShareCardSheetVisiblecopyUnableToShareThis,
              ),
            Builder(
              builder: (anchor) => CatchLinkRow(
                title: l10n.eventEntryShare,
                support: l10n.eventEntryPlacesLeft(places: mine.openPlaces),
                onTap: () => widget.onShare(anchor, mine),
              ),
            ),
          ],
        ],
      );
    }
    if (!view.open) {
      return CatchSection(
        title: title,
        children: [
          CatchFactRow(
            label: l10n.eventEntryClosedTitle,
            value: pair
                ? l10n.eventEntryPairClosedBody
                : l10n.eventEntryTeamClosedBody,
          ),
        ],
      );
    }
    return CatchSection(
      title: title,
      children: [
        ?failure,
        if (invite != null && invite.openPlaces > 0)
          CatchTaskRow.action(
            title: invite.name,
            support: l10n.eventEntryInvited(places: invite.openPlaces),
            action: CatchRowEndAction(
              label: l10n.eventEntryJoin,
              semanticLabel: l10n.eventEntryJoinNamed(name: invite.name),
              onPressed: _press(
                _Change.join,
                () => widget.onJoin(invite.entryId),
              ),
            ),
          )
        else if (invited)
          CatchFactRow(
            label: invite == null
                ? l10n.eventEntryGoneTitle
                : l10n.eventEntryFull(name: invite.name),
            value: l10n.eventEntryGoneBody,
          ),
        CatchLinkRow(
          title: pair ? l10n.eventEntryPairStart : l10n.eventEntryTeamStart,
          support: pair ? l10n.eventEntryPairAlone : l10n.eventEntryTeamAlone,
          busy: _runs(_Change.start),
          onTap: _press(_Change.start, widget.onStart),
        ),
      ],
    );
  }
}

/// Asks what to call a new pair or team. Completes with the name, empty when
/// the guest leaves it to us, or null when they change their mind.
Future<String?> showEventEntryNameSheet(
  BuildContext context, {
  required EventEntryKind kind,
}) => showCatchBottomSheet<String>(
  context: context,
  builder: (_) => EventEntryNameSheet(kind: kind),
);

enum _EntryField { name }

final _limits = <Object, CatchFieldLimits>{
  _EntryField.name: CatchContractConstraints
      .manageEventEntryCallablePayloadName
      .limits
      .whenGiven,
};

class EventEntryNameSheet extends StatefulWidget {
  const EventEntryNameSheet({super.key, required this.kind});

  final EventEntryKind kind;

  @override
  State<EventEntryNameSheet> createState() => _EventEntryNameSheetState();
}

class _EventEntryNameSheetState extends State<EventEntryNameSheet> {
  var _name = '';

  void _submit() => Navigator.of(context).pop(_name);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final start = widget.kind == EventEntryKind.pair
        ? l10n.eventEntryPairStart
        : l10n.eventEntryTeamStart;
    return CatchSheet.sections(
      [
        CatchFormScope(
          limits: _limits,
          child: CatchTextField(
            field: _EntryField.name,
            label: l10n.eventEntryName,
            help: l10n.eventEntryNameHint,
            mode: CatchTextFieldMode.name,
            optional: true,
            value: _name,
            onChanged: (name) => setState(() => _name = name),
            onDone: (_) => _submit(),
          ),
        ),
      ],
      title: start,
      primary: CatchDockAction(label: start, onPressed: _submit),
    );
  }
}
