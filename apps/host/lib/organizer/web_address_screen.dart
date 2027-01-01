import 'dart:async';

import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/web_address_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_web_address_repository.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Adding, checking or removing the address, one at a time.
final organizerWebAddressMutation = Mutation<void>();

/// The organizer's own web address: add one, copy what to set up where it was
/// bought, check it and remove it. Only the owner changes it.
class OrganizerWebAddressScreen extends ConsumerStatefulWidget {
  const OrganizerWebAddressScreen({super.key, this.initialOrganizerId});

  final String? initialOrganizerId;

  @override
  ConsumerState<OrganizerWebAddressScreen> createState() =>
      _OrganizerWebAddressScreenState();
}

class _OrganizerWebAddressScreenState
    extends ConsumerState<OrganizerWebAddressScreen> {
  String _hostname = '';
  WebAddressTask? _task;

  /// Why a record could not be copied or the address opened, in words.
  String? _problem;

  /// Runs one [task]. What went wrong shows from the mutation.
  Future<void> _run(
    WebAddressTask task,
    Future<void> Function(MutationTransaction tx) change,
  ) async {
    if (ref.read(organizerWebAddressMutation).isPending) return;
    setState(() {
      _task = task;
      _problem = null;
    });
    try {
      await organizerWebAddressMutation.run(ref, change);
      if (task == WebAddressTask.add) _hostname = '';
    } on Object {
      // The page shows it.
    }
    if (mounted) setState(() => _task = null);
  }

  Future<void> _remove(String organizerId, OrganizerWebAddress address) async {
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      copy: catchDialogCopy(l10n),
      context: context,
      title: l10n.hostWebAddressRemoveTitle(address: address.hostname),
      message: l10n.hostWebAddressRemoveBody,
      confirmLabel: l10n.hostWebAddressRemoveConfirm,
      cancelLabel: l10n.hostWebAddressKeep,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    await _run(
      WebAddressTask.remove,
      (tx) => tx
          .get(organizerWebAddressStandingProvider(organizerId).notifier)
          .remove(address),
    );
  }

  Future<void> _copy(String text) async {
    setState(() => _problem = null);
    try {
      // provider-graph: ownership-widget-async:_OrganizerWebAddressScreenState._copy:await:clipboardControllerProvider.copyText watch CAT156 -- Copying through the platform clipboard controller; the widget holds only why the last copy failed, to show it beside the button until the next try.
      await ref.read(clipboardControllerProvider).copyText(text);
      if (mounted) showCatchNotice(context, context.l10n.hostWebAddressCopied);
    } on Object catch (error) {
      if (mounted) {
        final l10n = context.l10n;
        setState(() => _problem = appErrorMessage(error, l10n: l10n));
      }
    }
  }

  Future<void> _open(Uri uri) async {
    setState(() => _problem = null);
    var opened = false;
    try {
      // provider-graph: ownership-widget-async:_OrganizerWebAddressScreenState._open:await:externalLinkControllerProvider.openExternal watch CAT156 -- Opening the address through the platform link controller; the widget holds only that the last try failed, to say so until the next one.
      opened = await ref.read(externalLinkControllerProvider).openExternal(uri);
    } on Object {
      // Said below, like a link that did not open.
    }
    if (opened || !mounted) return;
    final l10n = context.l10n;
    setState(() => _problem = l10n.safetySettingsScreenExternalLinkOpenFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.initialOrganizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final member = scope == null || organizer == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          );
    final Widget body;
    CatchDock? dock;
    Widget? titleCard;
    String? status;
    if (organizer == null || member == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else if (!member.isOwner) {
      body = OrganizerLockedBody(member: member);
    } else {
      final provider = organizerWebAddressStandingProvider(organizer.id);
      final standing = ref.watch(provider);
      final error =
          _problem ??
          switch (ref.watch(organizerWebAddressMutation)) {
            MutationError(:final error) => appErrorMessage(
              error,
              l10n: l10n,
              context: AppErrorContext.organizer,
            ),
            _ => null,
          };
      body = CatchAsyncBoundary<WebAddressStanding>(
        value: standing,
        onRetry: () => ref.invalidate(provider),
        errorContext: AppErrorContext.organizer,
        builder: (context, standing) => switch (standing.address) {
          // An ended one is shown once, so its records can be taken down.
          final address? => WebAddressStandingBody(
            address: address,
            canManage:
                standing.canManage && address.status != WebAddressStatus.ended,
            task: _task,
            error: error,
            onRemove: () => unawaited(_remove(organizer.id, address)),
            onCopy: (text) => unawaited(_copy(text)),
          ),
          null when !standing.canManage => CatchPageBody.screen(
            child: CatchEmptyState(
              title: l10n.hostWebAddressTitle,
              message: l10n.hostWebAddressUnavailable,
            ),
          ),
          null => WebAddressAddBody(
            value: _hostname,
            busy: _task != null,
            error: error,
            onChanged: (hostname) => setState(() {
              _hostname = hostname;
              _problem = null;
              organizerWebAddressMutation.reset(ref);
            }),
          ),
        },
      );
      final ready = catchAsyncStateFromAsyncValue(standing).value;
      final address = ready?.address;
      if (address != null) status = webAddressStatusText(l10n, address.status);
      if (ready == null || address != null || ready.canManage) {
        titleCard = WebAddressTitleCard(
          address: address,
          canManage: ready?.canManage ?? false,
          task: _task,
          onCheck: () => unawaited(
            _run(
              WebAddressTask.check,
              (tx) => tx.get(provider.notifier).check(address!),
            ),
          ),
          onAddAnother: () => ref.invalidate(provider),
          onOpen: (uri) => unawaited(_open(uri)),
        );
      }
      if (ready != null && ready.address == null && ready.canManage) {
        dock = CatchDock(
          primary: CatchDockAction(
            key: const ValueKey<String>('web-address-add'),
            label: l10n.hostWebAddressAdd,
            loading: _task == WebAddressTask.add,
            onPressed: _task != null || _hostname.trim().isEmpty
                ? null
                : () => unawaited(
                    _run(
                      WebAddressTask.add,
                      (tx) => tx.get(provider.notifier).request(_hostname),
                    ),
                  ),
          ),
        );
      }
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-web-address-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostWebAddressTitle,
          status: status,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        titleCard: titleCard,
        dock: dock,
        body: body,
      ),
    );
  }
}
