part of '../event_success_companion_screen.dart';

@immutable
class WingmanRequestActionState {
  const WingmanRequestActionState({this.isSaving = false, this.error});

  final bool isSaving;

  /// Why the last request or cancellation did not go through.
  final Object? error;
}

class WingmanRequestSection extends StatefulWidget {
  const WingmanRequestSection({
    super.key,
    required this.candidates,
    this.loading = false,
    this.othersHere = false,
    required this.actionState,
    required this.onSaveRequest,
    required this.onWithdrawRequest,
    this.existingRequest,
  });

  final List<PublicProfile> candidates;

  /// Who has checked in is still being read.
  final bool loading;

  /// Others have checked in, though none this guest asked to meet.
  final bool othersHere;
  final WingmanRequestActionState actionState;
  final Future<void> Function(PublicProfile target, String note) onSaveRequest;
  final Future<void> Function() onWithdrawRequest;
  final EventSuccessWingmanRequest? existingRequest;

  @override
  State<WingmanRequestSection> createState() => _WingmanRequestSectionState();
}

class _WingmanRequestSectionState extends State<WingmanRequestSection> {
  late String _note = widget.existingRequest?.isActive == true
      ? widget.existingRequest?.note ?? ''
      : '';
  String? _optimisticTargetUid;
  String? _savingTargetUid;
  bool _withdrawing = false;

  /// Whose row was pressed last; a failure stands over it.
  String? _pressedUid;

  /// One after the other: asking for someone replaces the one before.
  final _writes = WritesInTurn<void>();

  @override
  Widget build(BuildContext context) {
    final activeRequest = widget.existingRequest?.isActive == true
        ? widget.existingRequest
        : null;
    final requestedTargetUid = _optimisticTargetUid ?? activeRequest?.targetUid;
    final requested = widget.candidates
        .where((profile) => profile.uid == requestedTargetUid)
        .firstOrNull;
    final l10n = context.l10n;
    final error = widget.actionState.error;
    final withdraw = CatchRowEndAction(
      label: l10n.companionRequestCancel,
      semanticLabel: l10n.eventSuccessEventSuccessCompanionWingmanLabelWithdraw,
      onPressed: _withdrawing || requestedTargetUid == null
          ? null
          : () => _withdrawRequest(requestedTargetUid),
    );
    final section = CatchSection(
      children: [
        CatchTextField.paragraph(
          field: _GuestNoteField.wingman,
          label: l10n
              .eventSuccessEventSuccessCompanionWingmanTitlePrivateNoteToHost,
          value: _note,
          onChanged: (note) => setState(() => _note = note),
          lines: 2,
        ),
        if (widget.loading && requestedTargetUid == null)
          CatchSkeleton.content(
            child: CatchPersonRow(
              name: CatchSkeleton.samplePersonName,
              action: CatchRowEndAction(
                label:
                    l10n.eventSuccessEventSuccessCompanionWingmanLabelAskHost,
                onPressed: () {},
              ),
            ),
          )
        else if (widget.candidates.isEmpty && requestedTargetUid == null)
          CatchText(
            widget.othersHere
                ? l10n.companionNobodyMatches
                : l10n.eventSuccessEventSuccessCompanionWingmanTextNoCheckedInAttendees,
            tone: CatchTextTone.secondary,
          )
        else ...[
          if (requestedTargetUid != null) ...[
            if (error != null && _pressedUid == requestedTargetUid)
              CatchLocalizedErrorBanner(
                error,
                title: l10n.companionRequestCancelFailed,
                context: AppErrorContext.event,
              ),
            if (requested == null)
              CatchFactRow(
                label: l10n.companionRequestedRow,
                value: null,
                action: withdraw,
              )
            else
              CatchPersonRow(
                name: requested.name,
                imageUrl: requested.primaryPhotoThumbnailUrl,
                support: l10n.companionRequestedRow,
                action: withdraw,
              ),
          ],
          for (final candidate in widget.candidates.where(
            (profile) => profile.uid != requestedTargetUid,
          )) ...[
            if (error != null && _pressedUid == candidate.uid)
              CatchLocalizedErrorBanner(
                error,
                title: l10n.companionRequestFailed,
                context: AppErrorContext.event,
              ),
            CatchPersonRow(
              name: candidate.name,
              imageUrl: candidate.primaryPhotoThumbnailUrl,
              action: CatchRowEndAction(
                label: requestedTargetUid == null
                    ? l10n.eventSuccessEventSuccessCompanionWingmanLabelAskHost
                    : l10n.eventSuccessEventSuccessCompanionWingmanLabelSwitch,
                onPressed: _savingTargetUid == candidate.uid
                    ? null
                    : () => _saveRequest(candidate),
              ),
            ),
          ],
        ],
      ],
    );
    return CatchFormScope(limits: _guestNoteLimits, child: section);
  }

  Future<void> _saveRequest(PublicProfile candidate) async {
    final note = _note;
    // Sent in its turn even when the guest has left the page by then.
    final save = widget.onSaveRequest;
    setState(() => _pressedUid = _savingTargetUid = candidate.uid);
    try {
      // provider-graph: ownership-widget-async-callback:_WingmanRequestSectionState._saveRequest:await:widget.onSaveRequest watch CAT156 -- Existing bounded review signal at _WingmanRequestSectionState._saveRequest (await:widget.onSaveRequest). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await _writes.run(
        () => save(candidate, note),
        action: (candidate.uid, note),
      );
      if (!mounted) return;
      setState(() => _optimisticTargetUid = candidate.uid);
    } on Object {
      // The notice over the row says why.
    } finally {
      if (mounted && _savingTargetUid == candidate.uid) {
        setState(() => _savingTargetUid = null);
      }
    }
  }

  Future<void> _withdrawRequest(String uid) async {
    if (_withdrawing) return;
    setState(() {
      _pressedUid = uid;
      _withdrawing = true;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_WingmanRequestSectionState._withdrawRequest:await:widget.onWithdrawRequest watch CAT156 -- Existing bounded review signal at _WingmanRequestSectionState._withdrawRequest (await:widget.onWithdrawRequest). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await _writes.run(widget.onWithdrawRequest, action: 'withdraw');
      if (!mounted) return;
      setState(() => _optimisticTargetUid = null);
    } on Object {
      // The notice over the row says why.
    } finally {
      if (mounted) setState(() => _withdrawing = false);
    }
  }
}
