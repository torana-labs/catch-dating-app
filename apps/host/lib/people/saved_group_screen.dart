import 'dart:async';

import 'package:catch_host_app/people/saved_group_body.dart';
import 'package:catch_host_app/people/saved_group_controller.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A saved group: its rules, who matches now, and Save group or Delete. A
/// hand-picked group lists its people instead, a page at a time.
///
/// It watches [hostSavedGroupControllerProvider] and keeps the draft (the
/// At least value, and the name while the group is new). Save runs the
/// existing upsert with the attendance rule changed and every other rule
/// kept; Delete runs the existing archive; Message opens the existing
/// campaign composer for the group.
class HostSavedGroupScreen extends ConsumerStatefulWidget {
  const HostSavedGroupScreen({
    super.key,
    required this.organizerId,
    this.audienceId,
  });

  final String organizerId;

  /// The group to edit; null makes a new one.
  final String? audienceId;

  @override
  ConsumerState<HostSavedGroupScreen> createState() =>
      _HostSavedGroupScreenState();
}

class _HostSavedGroupScreenState extends ConsumerState<HostSavedGroupScreen> {
  String _name = '';
  int? _atLeast;
  String? _createRequestId;

  /// Pages of the group's people listed so far.
  int _memberPages = 1;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(
      hostSavedGroupControllerProvider(
        widget.organizerId,
        widget.audienceId,
        memberPages: _memberPages,
      ),
    );
    final mutations = [
      HostSavedGroupCommands.saveMutation,
      HostSavedGroupCommands.deleteMutation,
    ];
    keepNewestMutationFailure(ref, mutations);
    final [save, delete] = [
      for (final mutation in mutations) ref.watch(mutation),
    ];
    final busy = save.isPending || delete.isPending;
    final audience = state.audience;
    final creating = widget.audienceId == null;
    final atLeast =
        _atLeast ?? state.atLeast ?? (creating ? HostSavedGroupBody.fewest : 0);
    final changed = creating
        ? _name.trim().isNotEmpty
        : atLeast != (state.atLeast ?? 0);
    final ready =
        state.status == HostSavedGroupStatus.ready && !state.handPicked;
    // Leaving while it saves would hide whether it was saved.
    return PopScope(
      canPop: !busy,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-saved-group-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title:
                audience?.name ??
                (creating
                    ? l10n.hostPeopleGroupNew
                    : l10n.hostPeopleGroupKicker),
            kicker: audience == null ? null : l10n.hostPeopleGroupKicker,
            back: CatchTopBarBack(label: l10n.hostPeopleBackToPeople),
            action: audience == null
                ? null
                : CatchTopBarAction(
                    label: l10n.hostPeopleMessage,
                    onPressed: () => context.pushNamed(
                      Routes.hostInboxScreen.name,
                      queryParameters: {
                        'organizerId': widget.organizerId,
                        'workspace': 'campaigns',
                        'audienceId': audience.audienceId,
                        'compose': '1',
                      },
                    ),
                  ),
          ),
          body: AbsorbPointer(
            absorbing: busy,
            child: HostSavedGroupBody(
              state: state,
              atLeast: atLeast,
              name: creating ? _name : null,
              onName: (name) => setState(() => _name = name),
              onAtLeast: (value) => setState(() => _atLeast = value),
              onMorePeople: () => setState(() => _memberPages++),
              onOpenPerson: (person) => context.pushNamed(
                Routes.hostCustomerDetailScreen.name,
                pathParameters: {'contactId': person.contactId},
                queryParameters: {
                  'organizerId': widget.organizerId,
                  if (audience != null)
                    '_parentAudienceId': audience.audienceId,
                },
                extra: person.displayName,
              ),
              onRetry: () {
                final id = widget.audienceId;
                if (id != null) {
                  ref
                      .read(hostSavedGroupReadActionsProvider)
                      .refreshHostSavedGroup(widget.organizerId, id);
                }
              },
            ),
          ),
          dock: ready
              ? CatchDock(
                  header: switch (failedMutationError(save) ??
                      failedMutationError(delete)) {
                    final error? => CatchLocalizedErrorBanner(
                      error,
                      context: AppErrorContext.organizer,
                    ),
                    null => null,
                  },
                  primary: CatchDockAction(
                    label: l10n.hostPeopleGroupSave,
                    loading: save.isPending,
                    onPressed: changed
                        ? () => unawaited(_save(state, atLeast))
                        : null,
                  ),
                  secondary: audience == null
                      ? null
                      : CatchDockAction(
                          label: l10n.hostPeopleGroupDelete,
                          loading: delete.isPending,
                          destructive: true,
                          onPressed: () => unawaited(_delete(state)),
                        ),
                )
              : null,
        ),
      ),
    );
  }

  /// The wide dock doesn't hold its buttons itself.
  bool get _busy =>
      ref.read(HostSavedGroupCommands.saveMutation).isPending ||
      ref.read(HostSavedGroupCommands.deleteMutation).isPending;

  Future<void> _save(HostSavedGroupState state, int atLeast) async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final audience = state.audience;
    final requestId = audience == null
        ? _createRequestId ??= newHostSavedGroupRequestId()
        : newHostSavedGroupRequestId();
    try {
      final saved = await HostSavedGroupCommands.saveMutation.run(
        ref,
        (tx) => tx
            .get(hostSavedGroupCommandsProvider)
            .save(
              organizerId: widget.organizerId,
              requestId: requestId,
              name: audience?.name ?? _name.trim(),
              atLeast: atLeast,
              audience: audience,
            ),
      );
      if (!mounted) return;
      _createRequestId = null;
      if (audience == null) {
        context.pushReplacementNamed(
          Routes.hostSavedAudienceDetailScreen.name,
          pathParameters: {'audienceId': saved.audienceId},
          queryParameters: {'organizerId': widget.organizerId},
        );
      } else {
        setState(() => _atLeast = null);
      }
    } on Object {
      // The dock says why, from the mutation.
    }
  }

  Future<void> _delete(HostSavedGroupState state) async {
    final audience = state.audience;
    if (audience == null || _busy) return;
    try {
      await HostSavedGroupCommands.deleteMutation.run(
        ref,
        (tx) => tx
            .get(hostSavedGroupCommandsProvider)
            .delete(organizerId: widget.organizerId, audience: audience),
      );
      if (!mounted) return;
      hostWorkspaceDone(context);
    } on Object {
      // The dock says why, from the mutation.
    }
  }
}
