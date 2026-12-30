import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/data/forms/host_offer_event_targets_gateway.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Where the form is used: reusable for the organizer, or tied to one
/// upcoming event chosen from a paged list. A campaign form shows its
/// campaign and cannot be moved.
///
/// Reads the organizer's upcoming events through the editor's target list
/// and binds the draft through the editor's target command, only while the
/// signed-in account is still the one the editor is bound to.
class HostFormSettingsTargetSection extends ConsumerStatefulWidget {
  const HostFormSettingsTargetSection({
    super.key,
    required this.organizerId,
    required this.accountId,
    required this.definition,
    required this.editor,
    required this.hasPublishedVersion,
  });

  final String organizerId;
  final String accountId;
  final HostFormDefinition definition;
  final HostFormEditorController editor;

  /// A version is live; a new target applies from the next publish.
  final bool hasPublishedVersion;

  @override
  ConsumerState<HostFormSettingsTargetSection> createState() =>
      _HostFormSettingsTargetSectionState();
}

class _HostFormSettingsTargetSectionState
    extends ConsumerState<HostFormSettingsTargetSection> {
  HostFormTargetController? _targets;
  bool _choosing = false;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(covariant HostFormSettingsTargetSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.organizerId != widget.organizerId ||
        oldWidget.accountId != widget.accountId ||
        oldWidget.editor != widget.editor) {
      _bind();
    }
  }

  @override
  void dispose() {
    _targets
      ?..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  String? _currentAccountId() {
    final uid = catchAsyncStateFromAsyncValue(ref.read(uidProvider));
    if (!uid.isSettledData) return null;
    final value = uid.value;
    return value != null &&
            ref.read(firebaseAuthProvider).currentUser?.uid == value
        ? value
        : null;
  }

  void _bind() {
    _targets
      ?..removeListener(_changed)
      ..dispose();
    _choosing = false;
    _targets = HostFormTargetController(
      organizerId: widget.organizerId,
      accountId: widget.accountId,
      loadPage: ({required organizerId, cursor}) =>
          widget.editor.listTargetEvents(cursor: cursor),
      currentAccountId: _currentAccountId,
    )..addListener(_changed);
  }

  void _reusable() {
    final targets = _targets;
    if (targets == null || !targets.isCurrentAccount) return;
    widget.editor.updateTarget(
      kind: HostFormTargetKind.organizer,
      accountId: widget.accountId,
    );
    setState(() => _choosing = false);
  }

  void _openEvents() {
    final targets = _targets;
    if (targets == null || !targets.isCurrentAccount) return;
    setState(() => _choosing = true);
    if (!targets.loaded && !targets.loading) targets.refresh();
  }

  /// Makes an event, and reads the list again on the way back.
  Future<void> _newEvent() async {
    await context.pushNamed(
      Routes.hostCreateEventScreen.name,
      pathParameters: {'organizerId': widget.organizerId},
    );
    final targets = _targets;
    if (mounted && targets != null && targets.isCurrentAccount) {
      await targets.refresh();
    }
  }

  void _chooseEvent(HostOfferEventTarget event) {
    final targets = _targets;
    if (targets == null ||
        !targets.isCurrentAccount ||
        targets.event(event.eventId) != event) {
      return;
    }
    widget.editor.updateTarget(
      kind: HostFormTargetKind.event,
      eventId: event.eventId,
      accountId: widget.accountId,
    );
    setState(() => _choosing = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final targets = _targets;
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final visible =
        uid.isSettledData &&
        uid.value == widget.accountId &&
        ref.watch(firebaseAuthProvider).currentUser?.uid == widget.accountId &&
        targets?.isCurrentAccount == true;
    if (!visible || targets == null) return const SizedBox.shrink();
    final definition = widget.definition;
    final kind = definition.defaultTargetKind;
    final currentEventId = definition.defaultTargetId;
    if (kind == HostFormTargetKind.event &&
        !targets.loaded &&
        !targets.loading &&
        !targets.hasLoadFailure) {
      // Name the bound event once its page arrives.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            identical(_targets, targets) &&
            targets.isCurrentAccount &&
            !targets.loaded &&
            !targets.loading) {
          targets.refresh();
        }
      });
    }
    final currentEvent = currentEventId == null
        ? null
        : targets.event(currentEventId);
    final section = CatchSection(
      title: l10n.hostFormTargetTitle,
      dividers: CatchSectionPlacement.none,
      children: [
        if (widget.hasPublishedVersion)
          CatchText(
            l10n.hostFormTargetPublishedNotice,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (kind == HostFormTargetKind.campaign)
          CatchIndexRow(
            title: l10n.hostFormTargetTitle,
            subtitle: currentEventId ?? l10n.hostFormTargetUnavailable,
            onTap: null,
            end: const CatchRowEnd.none(),
          )
        else ...[
          CatchChoiceTile(
            key: const ValueKey<String>('host-form-target-reusable'),
            variant: CatchChoiceTileVariant.row,
            title: l10n.hostFormTargetReusable,
            selected: kind == HostFormTargetKind.organizer,
            contractExemption:
                'The versioned form definition validates its exact target.',
            onTap: kind == HostFormTargetKind.organizer ? null : _reusable,
          ),
          CatchChoiceTile(
            key: const ValueKey<String>('host-form-target-event'),
            variant: CatchChoiceTileVariant.row,
            title: l10n.hostFormTargetEvent,
            subtitle: kind == HostFormTargetKind.event && currentEventId != null
                ? (currentEvent?.name?.trim().isNotEmpty ?? false)
                      ? currentEvent!.name!
                      : currentEventId
                : null,
            selected: kind == HostFormTargetKind.event,
            contractExemption:
                'The versioned form definition validates its exact target.',
            onTap: _openEvents,
          ),
          if (kind == HostFormTargetKind.event &&
              currentEventId != null &&
              targets.bindingUnavailable(currentEventId))
            CatchNotice.inline(
              body: l10n.hostFormTargetUnavailable,
              tone: CatchNoticeTone.warning,
            ),
          // Open, the list below has this as its heading.
          if (!_choosing)
            CatchIndexRow(
              key: const ValueKey<String>('host-form-target-choose-event'),
              title: l10n.hostFormTargetSelectEvent,
              icon: CatchIcons.eventConfirmed,
              end: const CatchRowEnd.opens(),
              onTap: _openEvents,
            ),
        ],
      ],
    );
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        section,
        if (_choosing)
          HostFormTargetEventList(
            targets: targets,
            definition: definition,
            onChoose: _chooseEvent,
            onNewEvent: () => unawaited(_newEvent()),
          )
        // The event the form is for could not be named.
        else if (targets.hasLoadFailure)
          CatchSection.failed(
            message: l10n.hostPeopleComposeErrorTitle,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: targets.refresh,
          ),
      ],
    );
  }
}

/// The organizer's coming events to bind the form to, a page at a time, with
/// their loading, failed and empty states.
class HostFormTargetEventList extends StatelessWidget {
  const HostFormTargetEventList({
    super.key,
    required this.targets,
    required this.definition,
    required this.onChoose,
    required this.onNewEvent,
  });

  final HostFormTargetController targets;
  final HostFormDefinition definition;
  final ValueChanged<HostOfferEventTarget> onChoose;

  /// Makes an event to use the form for.
  final VoidCallback onNewEvent;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = l10n.hostFormTargetSelectEvent;
    if (targets.events.isEmpty && targets.hasLoadFailure) {
      return CatchSection.failed(
        title: title,
        message: l10n.hostPeopleComposeErrorTitle,
        retryLabel: l10n.sharedActionTryAgain,
        onRetry: targets.refresh,
      );
    }
    if (!targets.loaded) return CatchSection.loading(title: title);
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchSection(
          title: title,
          whenEmpty: CatchEmptyReason.needsFirst(
            title: l10n.emptyFormSettingsEventTitle,
            action: CatchEmptyAction(
              label: l10n.hostEventsNew,
              onPressed: onNewEvent,
            ),
          ),
          children: [
            for (final event in targets.events)
              CatchIndexRow(
                key: ValueKey<String>(
                  'host-form-target-event-${event.eventId}',
                ),
                title: (event.name?.trim().isNotEmpty ?? false)
                    ? event.name!
                    : l10n.hostEventOfferUntitledEvent,
                subtitle: AppTimeFormatters.dateTime(event.startTime.toLocal()),
                selected:
                    definition.defaultTargetKind == HostFormTargetKind.event &&
                    definition.defaultTargetId == event.eventId,
                end: const CatchRowEnd.opens(),
                onTap: () => onChoose(event),
              ),
          ],
        ),
        if (targets.hasLoadFailure)
          CatchSection.failed(
            message: l10n.loadFailedMoreEvents,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: targets.canLoadMore ? targets.loadMore : targets.refresh,
          )
        else if (targets.canLoadMore || targets.loading)
          CatchButton(
            label: l10n.hostEventOfferLoadMoreEvents,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            status: targets.loading
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: targets.loading ? null : targets.loadMore,
          ),
      ],
    );
  }
}
