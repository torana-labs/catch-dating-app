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
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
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

  /// Why the page did not open, or the text was not copied.
  String? _failure;

  /// Runs one [task]. What went wrong shows from the mutation.
  Future<void> _run(
    WebAddressTask task,
    Future<void> Function(MutationTransaction tx) change,
  ) async {
    if (ref.read(organizerWebAddressMutation).isPending) return;
    setState(() {
      _task = task;
      _failure = null;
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

  /// What went wrong before is over once something else is tried.
  void _start() {
    // One still on its way has yet to say how it ended.
    if (!ref.read(organizerWebAddressMutation).isPending) {
      organizerWebAddressMutation.reset(ref);
    }
    setState(() => _failure = null);
  }

  Future<void> _copy(String text) async {
    _start();
    try {
      await ref.read(clipboardControllerProvider).copyText(text);
      if (mounted) showCatchNotice(context, context.l10n.hostWebAddressCopied);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _failure = appErrorMessage(error, l10n: context.l10n));
      }
    }
  }

  Future<void> _open(Uri uri) async {
    _start();
    var opened = false;
    try {
      opened = await ref.read(externalLinkControllerProvider).openExternal(uri);
    } on Object {
      // The page says that it did not open.
    }
    if (!opened && mounted) {
      setState(
        () =>
            _failure = context.l10n.safetySettingsScreenExternalLinkOpenFailed,
      );
    }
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
      final error = switch (ref.watch(organizerWebAddressMutation)) {
        MutationError(:final error) => appErrorMessage(
          error,
          l10n: l10n,
          context: AppErrorContext.organizer,
        ),
        _ => _failure,
      };
      final read = catchAsyncStateFromAsyncValue(standing);
      final ready = read.value;
      final readError = read.error;
      WebAddressBody page(CatchData<WebAddressStanding> data) => WebAddressBody(
        data: data,
        typed: _hostname,
        onTyped: (typed) {
          _start();
          _hostname = typed;
        },
        task: _task,
        // Reading again can fail with the last standing still on the page.
        error:
            error ??
            (readError == null
                ? null
                : appErrorMessage(
                    readError,
                    l10n: l10n,
                    context: AppErrorContext.organizer,
                  )),
        onRemove: (address) => unawaited(_remove(organizer.id, address)),
        onCopy: (text) => unawaited(_copy(text)),
      );
      body = CatchAsyncBoundary<WebAddressStanding>(
        value: standing,
        retainDataOn: CatchAsyncBoundaryMode.values.toSet(),
        onRetry: () => ref.invalidate(provider),
        loadingBuilder: (_) => page(const CatchData.loading()),
        errorBuilder: (context, error, _, onRetry) => page(
          catchDataFailed(
            context,
            error,
            failed: l10n.hostWebAddressReadFailed,
            errorContext: AppErrorContext.organizer,
            onRetry: onRetry,
          ),
        ),
        builder: (_, ready) => page(
          ready.address == null && !ready.canManage
              ? CatchData.empty(
                  CatchEmptyState(
                    title: l10n.hostWebAddressTitle,
                    message: l10n.hostWebAddressUnavailable,
                  ),
                )
              // An ended one is shown once, so its records can be taken down.
              : CatchData.ready(ready),
        ),
      );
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
            onPressed: _hostname.trim().isEmpty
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
