// architecture: provider-free
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A guest's pair or team, on events where people can come as one:
/// join the one from a link, start one, or do nothing and be placed.
class EventEntrySection extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final view = this.view;
    if (!says(view, invited: invited)) return const SizedBox.shrink();
    if (view == null) {
      return CatchSection(
        title: l10n.eventEntryTeamTitle,
        children: [
          CatchIndexRow(
            icon: CatchIcons.people,
            title: failed
                ? l10n.eventEntryUnavailableTitle
                : l10n.eventEntryLoading,
            subtitle: failed ? l10n.eventEntryUnavailableBody : null,
            end: failed
                ? CatchRowEnd.action(
                    label: l10n.eventPageChatRetry,
                    onPressed: onRetry,
                  )
                : const CatchRowEnd.none(),
            onTap: null,
          ),
        ],
      );
    }
    final pair = view.kind == EventEntryKind.pair;
    final mine = view.mine;
    final invite = view.invited;
    final title = pair ? l10n.eventEntryPairTitle : l10n.eventEntryTeamTitle;
    final failure = switch (error) {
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
          CatchIndexRow(
            icon: CatchIcons.people,
            title: invite.name,
            body: l10n.eventEntryInvitedFirst,
            end: const CatchRowEnd.none(),
            onTap: null,
          ),
        ],
      );
    }
    if (mine != null) {
      return CatchSection(
        title: title,
        children: [
          ?failure,
          CatchIndexRow(
            icon: CatchIcons.people,
            title: mine.name,
            body: mine.memberNames.join(', '),
            end: view.open
                ? CatchRowEnd.action(
                    label: l10n.eventEntryLeave,
                    semanticLabel: l10n.eventEntryLeaveNamed(name: mine.name),
                    onPressed: pending ? null : onLeave,
                  )
                : const CatchRowEnd.none(),
            onTap: null,
          ),
          if (view.open && mine.openPlaces > 0) ...[
            if (shareFailed)
              CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                body: l10n.coreCatchShareCardSheetVisiblecopyUnableToShareThis,
              ),
            Builder(
              builder: (anchor) => CatchIndexRow(
                icon: CatchIcons.share,
                title: l10n.eventEntryShare,
                body: l10n.eventEntryPlacesLeft(places: mine.openPlaces),
                end: const CatchRowEnd.opens(),
                onTap: () => onShare(anchor, mine),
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
          CatchIndexRow(
            icon: CatchIcons.people,
            title: l10n.eventEntryClosedTitle,
            body: pair
                ? l10n.eventEntryPairClosedBody
                : l10n.eventEntryTeamClosedBody,
            end: const CatchRowEnd.none(),
            onTap: null,
          ),
        ],
      );
    }
    return CatchSection(
      title: title,
      children: [
        ?failure,
        if (invite != null && invite.openPlaces > 0)
          CatchIndexRow(
            icon: CatchIcons.people,
            title: invite.name,
            body: l10n.eventEntryInvited(places: invite.openPlaces),
            end: CatchRowEnd.action(
              label: l10n.eventEntryJoin,
              semanticLabel: l10n.eventEntryJoinNamed(name: invite.name),
              onPressed: pending ? null : () => onJoin(invite.entryId),
            ),
            onTap: null,
          )
        else if (invited)
          CatchIndexRow(
            icon: CatchIcons.people,
            title: invite == null
                ? l10n.eventEntryGoneTitle
                : l10n.eventEntryFull(name: invite.name),
            body: l10n.eventEntryGoneBody,
            end: const CatchRowEnd.none(),
            onTap: null,
          ),
        CatchIndexRow(
          icon: CatchIcons.add,
          title: pair ? l10n.eventEntryPairStart : l10n.eventEntryTeamStart,
          body: pair ? l10n.eventEntryPairAlone : l10n.eventEntryTeamAlone,
          end: CatchRowEnd.opens(busy: pending),
          onTap: pending ? null : onStart,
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

class EventEntryNameSheet extends StatefulWidget {
  const EventEntryNameSheet({super.key, required this.kind});

  final EventEntryKind kind;

  @override
  State<EventEntryNameSheet> createState() => _EventEntryNameSheetState();
}

class _EventEntryNameSheetState extends State<EventEntryNameSheet> {
  /// `name` in contracts/callables/manage_event_entry_payload.schema.json.
  static const _maxLength = 40;

  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_name.text);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final start = widget.kind == EventEntryKind.pair
        ? l10n.eventEntryPairStart
        : l10n.eventEntryTeamStart;
    return CatchSheet.sections(
      [
        CatchFieldLanes.single(
          child: CatchField.input(
            copy: catchFieldCopy(l10n),
            title: l10n.eventEntryName,
            contractExemption:
                'manageEventEntry checks the name; its limit joins the bindings.',
            labelMode: CatchFieldLabelTextMode.optional,
            controller: _name,
            maxLength: _maxLength,
            helperText: l10n.eventEntryNameHint,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
        ),
      ],
      title: start,
      primary: CatchDockAction(label: start, onPressed: _submit),
    );
  }
}
