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
    required this.actionState,
    required this.onSaveRequest,
    required this.onWithdrawRequest,
    this.existingRequest,
  });

  final List<PublicProfile> candidates;
  final WingmanRequestActionState actionState;
  final Future<void> Function(PublicProfile target, String note) onSaveRequest;
  final Future<void> Function() onWithdrawRequest;
  final EventSuccessWingmanRequest? existingRequest;

  @override
  State<WingmanRequestSection> createState() => _WingmanRequestSectionState();
}

class _WingmanRequestSectionState extends State<WingmanRequestSection> {
  late final TextEditingController _noteController = TextEditingController(
    text: widget.existingRequest?.isActive == true
        ? widget.existingRequest?.note ?? ''
        : '',
  );
  String? _optimisticTargetUid;
  String? _savingTargetUid;
  bool _withdrawing = false;

  /// Whose row was pressed last; a failure stands over it.
  String? _pressedUid;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saving = widget.actionState.isSaving || _savingTargetUid != null;
    final withdrawing = widget.actionState.isSaving || _withdrawing;
    final activeRequest = widget.existingRequest?.isActive == true
        ? widget.existingRequest
        : null;
    final requestedTargetUid = _optimisticTargetUid ?? activeRequest?.targetUid;
    final l10n = context.l10n;
    final error = widget.actionState.error;
    return CatchSection(
      children: [
        CatchFieldLanes.single(
          child: CatchField.input(
            copy: catchFieldCopy(l10n),
            title: l10n
                .eventSuccessEventSuccessCompanionWingmanTitlePrivateNoteToHost,
            contract:
                CatchContractConstraints.eventSuccessWingmanRequestDocumentNote,
            controller: _noteController,
            maxLines: 2,
          ),
        ),
        if (widget.candidates.isEmpty && requestedTargetUid == null)
          CatchText(
            l10n.eventSuccessEventSuccessCompanionWingmanTextNoCheckedInAttendees,
            tone: CatchTextTone.secondary,
          )
        else ...[
          // The card above names them, so the row only takes it back.
          if (requestedTargetUid != null) ...[
            if (error != null && _pressedUid == requestedTargetUid)
              CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
            CatchIndexRow(
              title: l10n.companionRequestedRow,
              end: CatchRowEnd.action(
                label: l10n.companionRequestCancel,
                semanticLabel:
                    l10n.eventSuccessEventSuccessCompanionWingmanLabelWithdraw,
                onPressed: withdrawing
                    ? null
                    : () => _withdrawRequest(requestedTargetUid),
              ),
              onTap: null,
            ),
          ],
          for (final candidate in widget.candidates.where(
            (profile) => profile.uid != requestedTargetUid,
          )) ...[
            if (error != null && _pressedUid == candidate.uid)
              CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
            CatchIndexRow(
              leading: CatchAvatar.system(
                size: CatchAvatarSize.md,
                name: candidate.name,
                imageUrl: candidate.primaryPhotoThumbnailUrl,
              ),
              title: candidate.name,
              end: CatchRowEnd.action(
                label: requestedTargetUid == null
                    ? l10n.eventSuccessEventSuccessCompanionWingmanLabelAskHost
                    : l10n.eventSuccessEventSuccessCompanionWingmanLabelSwitch,
                onPressed: saving ? null : () => _saveRequest(candidate),
              ),
              onTap: null,
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _saveRequest(PublicProfile candidate) async {
    setState(() => _pressedUid = _savingTargetUid = candidate.uid);
    try {
      // provider-graph: ownership-widget-async-callback:_WingmanRequestSectionState._saveRequest:await:widget.onSaveRequest watch CAT156 -- Existing bounded review signal at _WingmanRequestSectionState._saveRequest (await:widget.onSaveRequest). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await widget.onSaveRequest(candidate, _noteController.text);
      if (!mounted) return;
      setState(() => _optimisticTargetUid = candidate.uid);
    } on Object {
      // The notice over the row says why.
    } finally {
      if (mounted) setState(() => _savingTargetUid = null);
    }
  }

  Future<void> _withdrawRequest(String uid) async {
    setState(() {
      _pressedUid = uid;
      _withdrawing = true;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_WingmanRequestSectionState._withdrawRequest:await:widget.onWithdrawRequest watch CAT156 -- Existing bounded review signal at _WingmanRequestSectionState._withdrawRequest (await:widget.onWithdrawRequest). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await widget.onWithdrawRequest();
      if (!mounted) return;
      setState(() => _optimisticTargetUid = null);
    } on Object {
      // The notice over the row says why.
    } finally {
      if (mounted) setState(() => _withdrawing = false);
    }
  }
}
