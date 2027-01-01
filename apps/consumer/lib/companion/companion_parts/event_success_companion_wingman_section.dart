part of '../event_success_companion_screen.dart';

@immutable
class WingmanRequestActionState {
  const WingmanRequestActionState({this.isSaving = false});

  final bool isSaving;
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
    // Still asked for, but no longer among the people here.
    final requestedElsewhere =
        requestedTargetUid != null &&
        !widget.candidates.any((profile) => profile.uid == requestedTargetUid);
    final l10n = context.l10n;
    return CompanionStageSurface(
      child: CatchStack(
        children: [
          CatchFieldLanes.single(
            child: CatchField.input(
              copy: catchFieldCopy(l10n),
              title: l10n
                  .eventSuccessEventSuccessCompanionWingmanTitlePrivateNoteToHost,
              contract: CatchContractConstraints
                  .eventSuccessWingmanRequestDocumentNote,
              controller: _noteController,
              maxLines: 2,
            ),
          ),
          if (widget.candidates.isEmpty && !requestedElsewhere)
            CatchText(
              l10n.eventSuccessEventSuccessCompanionWingmanTextNoCheckedInAttendees,
              tone: CatchTextTone.secondary,
            )
          else
            CatchSection(
              children: [
                if (requestedElsewhere)
                  CatchIndexRow(
                    title: l10n.companionRequestedRow,
                    end: CatchRowEnd.action(
                      label: l10n.companionRequestCancel,
                      semanticLabel: l10n
                          .eventSuccessEventSuccessCompanionWingmanLabelWithdraw,
                      onPressed: withdrawing ? null : _withdrawRequest,
                    ),
                    onTap: null,
                  ),
                for (final candidate in widget.candidates)
                  CatchIndexRow(
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.md,
                      name: candidate.name,
                      imageUrl: candidate.primaryPhotoThumbnailUrl,
                    ),
                    title: candidate.name,
                    end: candidate.uid == requestedTargetUid
                        ? CatchRowEnd.action(
                            label: l10n.companionRequestCancel,
                            semanticLabel: l10n
                                .eventSuccessEventSuccessCompanionWingmanLabelWithdraw,
                            onPressed: withdrawing ? null : _withdrawRequest,
                          )
                        : CatchRowEnd.action(
                            label: requestedTargetUid == null
                                ? l10n.eventSuccessEventSuccessCompanionWingmanLabelAskHost
                                : l10n.eventSuccessEventSuccessCompanionWingmanLabelSwitch,
                            onPressed: saving
                                ? null
                                : () => _saveRequest(candidate),
                          ),
                    onTap: null,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _saveRequest(PublicProfile candidate) async {
    setState(() => _savingTargetUid = candidate.uid);
    try {
      // provider-graph: ownership-widget-async-callback:_WingmanRequestSectionState._saveRequest:await:widget.onSaveRequest watch CAT156 -- Existing bounded review signal at _WingmanRequestSectionState._saveRequest (await:widget.onSaveRequest). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await widget.onSaveRequest(candidate, _noteController.text);
      if (!mounted) return;
      setState(() => _optimisticTargetUid = candidate.uid);
    } finally {
      if (mounted) setState(() => _savingTargetUid = null);
    }
  }

  Future<void> _withdrawRequest() async {
    setState(() => _withdrawing = true);
    try {
      // provider-graph: ownership-widget-async-callback:_WingmanRequestSectionState._withdrawRequest:await:widget.onWithdrawRequest watch CAT156 -- Existing bounded review signal at _WingmanRequestSectionState._withdrawRequest (await:widget.onWithdrawRequest). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await widget.onWithdrawRequest();
      if (!mounted) return;
      setState(() => _optimisticTargetUid = null);
    } finally {
      if (mounted) setState(() => _withdrawing = false);
    }
  }
}
