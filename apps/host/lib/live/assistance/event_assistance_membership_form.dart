import 'dart:math';

import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_membership_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_membership.dart';
import 'package:catch_live/domain/event_assistance_membership_change.dart';
import 'package:catch_live/domain/event_assistance_membership_receivers.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Which group a guest is in, and what the host can change about it. A request
/// to another host never shows as if they had said yes.
class EventAssistanceMembershipForm extends StatefulWidget {
  const EventAssistanceMembershipForm({
    super.key,
    required this.guestName,
    required this.facts,
    required this.phase,
    required this.actorUid,
    required this.onDone,
    this.handoverReview,
    this.submittedDecision,
    this.contextMessage,
    this.readOnly,
    this.error,
    this.onDecide,
    this.onRetry,
    this.onReload,
  });
  final String guestName;
  final AssistanceMembershipFacts facts;
  final EventAssistancePhase phase;
  final String actorUid;
  final AssistanceMembershipHandoverReview? handoverReview;
  final AssistanceMembershipDecision? submittedDecision;
  final String? contextMessage;

  /// Why nothing can be changed, when there is a reason of its own.
  final String? readOnly;
  final Object? error;
  final ValueChanged<AssistanceMembershipDecision>? onDecide;
  final VoidCallback? onRetry, onReload;
  final VoidCallback onDone;
  @override
  State<EventAssistanceMembershipForm> createState() =>
      _EventAssistanceMembershipFormState();
}

class _EventAssistanceMembershipFormState
    extends State<EventAssistanceMembershipForm> {
  late AssistanceMembershipAction? _action = widget.submittedDecision?.action;
  late String? _groupId = switch (widget.submittedDecision) {
    AssistancePlaceGroup(:final groupId) ||
    AssistanceProposeGroup(:final groupId) => groupId,
    _ => null,
  };
  late String? _receiverId = switch (widget.submittedDecision) {
    AssistanceProposeGroup(:final receivingOperatorId) => receivingOperatorId,
    _ => null,
  };
  late int? _expiresAt = switch (widget.submittedDecision) {
    AssistanceProposeGroup(:final expiresAt) => expiresAt,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final facts = widget.facts;
    final ready = widget.phase == EventAssistancePhase.ready;
    final saved = widget.phase == EventAssistancePhase.saved;
    final action = _action;
    final placing = action == AssistanceMembershipAction.place;
    final proposing = action == AssistanceMembershipAction.propose;
    final groups = facts.groups
        .where((g) => !proposing || g.groupId != facts.accepted?.groupId)
        .toList();
    final offered =
        widget.handoverReview?.receivers
            .where((r) => r.groups.containsKey(_groupId))
            .toList() ??
        const <AssistanceMembershipReceiver>[];
    final receivers = offered
        .where((r) => r.operatorId == widget.actorUid || r.displayName != null)
        .toList();
    final unnamed = receivers.length != offered.length;
    final receiver = receivers
        .where((r) => r.operatorId == _receiverId)
        .firstOrNull;
    final latest = receiver?.groups[_groupId];
    final expiry = latest == null
        ? null
        : _expiresAt ?? min(facts.serverTime + 600000, latest);
    final expiries = <int>{
      ?latest,
      for (final minutes in [5, 10, 15, 30])
        if (latest != null && facts.serverTime + minutes * 60000 < latest)
          facts.serverTime + minutes * 60000,
      ?expiry,
    }.toList()..sort();
    final decision = switch (action) {
      null => null,
      AssistanceMembershipAction.place =>
        _groupId == null ? null : AssistancePlaceGroup(_groupId!),
      AssistanceMembershipAction.propose =>
        _groupId == null || receiver == null || expiry == null
            ? null
            : AssistanceProposeGroup(
                groupId: _groupId!,
                receivingOperatorId: receiver.operatorId,
                expiresAt: expiry,
              ),
      AssistanceMembershipAction.accept => const AssistanceAcceptGroup(),
      AssistanceMembershipAction.reject => const AssistanceRejectGroup(),
      AssistanceMembershipAction.cancel => const AssistanceCancelGroup(),
      AssistanceMembershipAction.leave => const AssistanceLeaveGroup(),
    };
    final nobodyToAsk =
        widget.handoverReview == null &&
        facts.actions.contains(AssistanceMembershipAction.propose);
    final message = [
      if (facts.membership is AssistanceChangedMembership)
        l10n.eventAssistanceGroupPrevious,
      ?assistanceMembershipTransferCopy(l10n, facts),
    ].join('\n');
    void pick(VoidCallback change) {
      if (ready) setState(change);
    }

    return EventAssistanceDecisionSheet(
      [
        if (widget.contextMessage case final message?)
          CatchText(
            message,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        CatchSection(
          footer: message.isEmpty
              ? null
              : CatchText(
                  message,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
          children: [
            CatchFactRow(
              label: l10n.eventAssistanceGroupCurrent,
              value: assistanceMembershipGroupLabel(
                l10n,
                facts,
                facts.accepted?.groupId,
              ),
            ),
          ],
        ),
        if (!saved && (facts.actions.isNotEmpty || action != null))
          CatchSection(
            dividers: CatchSectionPlacement.spaced,
            children: [
              for (final choice in AssistanceMembershipAction.values)
                if (facts.actions.contains(choice) || choice == action)
                  CatchChoiceTile(
                    key: ValueKey('membership.choose.${choice.name}'),
                    variant: CatchChoiceTileVariant.row,
                    contractExemption:
                        'One decision of the group command, which the server '
                        'checks whole.',
                    title: assistanceMembershipActionLabel(l10n, choice),
                    subtitle:
                        choice == AssistanceMembershipAction.propose &&
                            nobodyToAsk
                        ? l10n.eventAssistanceGroupNoReceivers
                        : assistanceMembershipActionBody(l10n, choice),
                    selected: choice == action,
                    onTap:
                        choice == AssistanceMembershipAction.propose &&
                            nobodyToAsk
                        ? null
                        : () => pick(() {
                            if (_action == choice) return;
                            _action = choice;
                            _groupId = null;
                            _receiverId = null;
                            _expiresAt = null;
                          }),
                  ),
            ],
          ),
        if (!saved && (placing || proposing))
          CatchSection(
            children: [
              CatchChoiceField<String>(
                key: const ValueKey('membership.group'),
                label: l10n.eventAssistanceGroupChoose,
                value: _groupId,
                options: [
                  for (final group in groups)
                    CatchSelectionMenuItem(
                      value: group.groupId,
                      label: assistanceMembershipGroupLabel(
                        l10n,
                        facts,
                        group.groupId,
                      ),
                    ),
                ],
                onChanged: (id) => pick(() {
                  _groupId = id;
                  _receiverId = null;
                  _expiresAt = null;
                }),
              ),
              if (proposing && receivers.isNotEmpty)
                CatchChoiceField<String>(
                  key: const ValueKey('membership.receiver'),
                  label: l10n.eventAssistanceGroupReceiver,
                  help: unnamed ? l10n.eventAssistanceGroupMissingName : null,
                  value: _receiverId,
                  options: [
                    for (final receiver in receivers)
                      CatchSelectionMenuItem(
                        value: receiver.operatorId,
                        label: receiver.operatorId == widget.actorUid
                            ? l10n.eventAssistanceGroupYou
                            : receiver.displayName!,
                      ),
                  ],
                  onChanged: (id) => pick(() {
                    _receiverId = id;
                    _expiresAt = null;
                  }),
                ),
              if (proposing && expiry != null)
                CatchChoiceField<int>(
                  key: const ValueKey('membership.deadline'),
                  label: l10n.eventAssistanceGroupDeadline,
                  value: expiry,
                  options: [
                    for (final at in expiries)
                      CatchSelectionMenuItem(
                        value: at,
                        label: AppTimeFormatters.time(
                          DateTime.fromMillisecondsSinceEpoch(at),
                        ),
                      ),
                  ],
                  onChanged: (at) => pick(() => _expiresAt = at),
                ),
            ],
          ),
        if (!saved && proposing && _groupId != null && receivers.isEmpty)
          CatchNotice.inline(
            tone: CatchNoticeTone.neutral,
            body: unnamed
                ? l10n.eventAssistanceGroupMissingName
                : l10n.eventAssistanceGroupNoReceivers,
          ),
      ],
      title: widget.guestName,
      subtitle: l10n.eventAssistanceGroupBody,
      phase: widget.phase,
      readOnly: facts.actions.isEmpty
          ? widget.readOnly ?? l10n.eventAssistanceGroupNoActions
          : null,
      save: CatchDockAction(
        key: const ValueKey('membership.save'),
        label: l10n.eventAssistanceGroupConfirm,
        onPressed: decision == null || widget.onDecide == null
            ? null
            : () => widget.onDecide!(decision),
      ),
      secondary: nobodyToAsk
          ? CatchDockAction(
              label: l10n.eventAssistanceGroupRefresh,
              onPressed: widget.onReload,
            )
          : null,
      onRetry: widget.onRetry,
      onReload: widget.onReload,
      onDone: widget.onDone,
      error: widget.error,
      changed: l10n.eventAssistanceGroupChanged,
    );
  }
}
