import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/data/forms/host_offer_event_targets_gateway.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_host_app/forms/host_event_time.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Who the form is for: everyone, again and again, or the guests of one
/// upcoming event picked from a sheet. A campaign form can't be moved.
///
/// Reads the organizer's upcoming events through the editor's target list
/// and binds the draft through the editor's target command, only while the
/// signed-in account is still the one the editor is bound to.
class HostFormTargetField extends ConsumerStatefulWidget
    with CatchOutlinedField {
  const HostFormTargetField({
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
  ConsumerState<HostFormTargetField> createState() =>
      _HostFormTargetFieldState();
}

class _HostFormTargetFieldState extends ConsumerState<HostFormTargetField> {
  HostFormTargetController? _targets;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(covariant HostFormTargetField oldWidget) {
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
    _targets = HostFormTargetController(
      organizerId: widget.organizerId,
      accountId: widget.accountId,
      loadPage: ({required organizerId, cursor}) =>
          widget.editor.listTargetEvents(cursor: cursor),
      currentAccountId: _currentAccountId,
    )..addListener(_changed);
  }

  /// Binds the form to [eventId], or to every event for null.
  void _bindTo(String? eventId) {
    final targets = _targets;
    if (targets == null ||
        !targets.isCurrentAccount ||
        eventId != null && targets.event(eventId) == null) {
      return;
    }
    widget.editor.updateTarget(
      kind: eventId == null
          ? HostFormTargetKind.organizer
          : HostFormTargetKind.event,
      eventId: eventId,
      accountId: widget.accountId,
    );
  }

  Future<void> _open(HostFormTargetController targets) async {
    if (!targets.isCurrentAccount) return;
    if (targets.hasLoadFailure || !targets.loaded && !targets.loading) {
      unawaited(targets.refresh());
    }
    final definition = widget.definition;
    await showCatchBottomSheet<void>(
      context: context,
      builder: (sheetContext) => HostFormTargetSheet(
        targets: targets,
        eventId: definition.defaultTargetKind == HostFormTargetKind.event
            ? definition.defaultTargetId
            : null,
        onChoose: (eventId) {
          Navigator.of(sheetContext).pop();
          _bindTo(eventId);
        },
      ),
    );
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
    final kind = widget.definition.defaultTargetKind;
    final eventId = kind == HostFormTargetKind.event
        ? widget.definition.defaultTargetId
        : null;
    if (eventId != null &&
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
    final event = eventId == null ? null : targets.event(eventId);
    return CatchPickerField(
      key: const ValueKey<String>('host-form-target'),
      label: l10n.hostFormTargetTitle,
      text: switch (kind) {
        HostFormTargetKind.organizer => l10n.hostFormTargetReusable,
        HostFormTargetKind.campaign => l10n.hostFormTargetCampaign,
        HostFormTargetKind.event when event != null => _eventName(l10n, event),
        HostFormTargetKind.event => l10n.hostFormTargetEvent,
      },
      help: widget.hasPublishedVersion
          ? l10n.hostFormTargetPublishedNotice
          : null,
      error: eventId == null || event != null
          ? null
          : targets.hasLoadFailure
          ? l10n.hostFormTargetLoadFailed
          : targets.bindingUnavailable(eventId)
          ? l10n.hostFormTargetUnavailable
          : null,
      onOpen: kind == HostFormTargetKind.campaign
          ? null
          : () => unawaited(_open(targets)),
    );
  }
}

String _eventName(AppLocalizations l10n, HostOfferEventTarget event) =>
    event.name?.trim().isNotEmpty ?? false
    ? event.name!.trim()
    : l10n.hostFormsOfferUntitledEvent;

/// Who the form is for, one tap each: everyone, or one of the organizer's
/// upcoming events, a page at a time.
class HostFormTargetSheet extends StatelessWidget {
  const HostFormTargetSheet({
    super.key,
    required this.targets,
    required this.eventId,
    required this.onChoose,
  });

  final HostFormTargetController targets;

  /// The event chosen now; null for every event.
  final String? eventId;

  /// Hears an event's id, or null for every event.
  final ValueChanged<String?> onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: targets,
      builder: (context, _) {
        final failed = targets.hasLoadFailure;
        return CatchSheet.sections([
          CatchSection(
            children: [
              CatchMenuRow<bool>.sheet(
                key: const ValueKey<String>('host-form-target-reusable'),
                item: CatchMenuItem(
                  value: true,
                  label: l10n.hostFormTargetReusable,
                  selected: eventId == null,
                  variant: CatchMenuItemVariant.choice,
                ),
                onSelected: (_, _) => onChoose(null),
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostFormTargetEvent,
            empty: l10n.hostFormTargetNoUpcomingEvents,
            more: failed || targets.canLoadMore || targets.loading
                ? CatchSectionMore(
                    label: failed
                        ? l10n.sharedActionTryAgain
                        : l10n.hostEventOfferLoadMoreEvents,
                    error: failed ? l10n.hostFormTargetLoadFailed : null,
                    status: targets.loading
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: targets.canLoadMore
                        ? targets.loadMore
                        : targets.refresh,
                  )
                : null,
            children: [
              for (final event in targets.events)
                CatchEventRow(
                  key: ValueKey<String>(
                    'host-form-target-event-${event.eventId}',
                  ),
                  title: _eventName(l10n, event),
                  date: hostEventDate(event.startTime, event.timezone),
                  support: hostOfferTime(
                    event.startTime,
                    timezone: event.timezone,
                  ),
                  selected: event.eventId == eventId,
                  onTap: () => onChoose(event.eventId),
                ),
            ],
          ),
        ], title: l10n.hostFormTargetTitle);
      },
    );
  }
}
