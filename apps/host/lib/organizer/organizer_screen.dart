import 'dart:async';

import 'package:catch_host_app/organizer/organizer_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_loading_body.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The Organizer tab: the organizer's name and whether its page is live, then
/// the last thirty days, money, the team and its tools, and the host's own
/// settings. It resolves the account and the selected organizer, watches
/// [organizerTabControllerProvider] and turns the body's actions into
/// navigation; every read behind it is a listener or a cached read. Another
/// organizer is a long press on the tab, or a row in Settings, away.
class OrganizerScreen extends ConsumerStatefulWidget {
  const OrganizerScreen({super.key, this.initialOrganizerId});

  final String? initialOrganizerId;

  @override
  ConsumerState<OrganizerScreen> createState() => _OrganizerScreenState();
}

class _OrganizerScreenState extends ConsumerState<OrganizerScreen> {
  /// The organizer whose link the last tap didn't copy.
  String? _uncopiedLinkOf;

  @override
  Widget build(BuildContext context) {
    Future<void> copyLink(BuildContext context, Organizer organizer) async {
      final link = organizerPageUri(organizer);
      if (link == null) return;
      final l10n = context.l10n;
      setState(() => _uncopiedLinkOf = null);
      try {
        // provider-graph: ownership-widget-async:_OrganizerScreenState.build:await:clipboardControllerProvider.copyText watch CAT156 -- Copying through the platform clipboard controller; the widget holds only that the last try failed, to say so until the next one.
        await ref.read(clipboardControllerProvider).copyText(link.toString());
        if (context.mounted) {
          showCatchNotice(context, l10n.hostOrganizerTabLinkCopied);
        }
      } on Object {
        if (mounted) setState(() => _uncopiedLinkOf = organizer.id);
      }
    }

    // A part of the tab with its own address.
    void openPart(BuildContext context, String organizerId, String part) =>
        unawaited(
          context.pushNamed(
            Routes.hostOrganizerScreen.name,
            queryParameters: {'organizerId': organizerId, 'tab': part},
          ),
        );

    Future<void> open(BuildContext context, String organizerId, Routes route) =>
        context.pushNamed<void>(
          route.name,
          queryParameters: {'organizerId': organizerId},
        );

    Future<void> act(
      BuildContext context,
      Organizer organizer,
      OrganizerAction action,
    ) async {
      final id = organizer.id;
      switch (action) {
        case OrganizerAction.editPage:
          openPart(context, id, 'page');
        case OrganizerAction.pageNotes:
          openPart(context, id, 'notes');
        case OrganizerAction.copyLink:
          await copyLink(context, organizer);
        case OrganizerAction.journey:
          openPart(context, id, 'journey');
        case OrganizerAction.insights:
          openPart(context, id, 'insights');
        case OrganizerAction.retryNumbers:
          ref.read(hostOrganizerReadActionsProvider).retryNumbers(organizer);
        case OrganizerAction.createEvent:
          await context.pushNamed<void>(
            Routes.hostCreateEventScreen.name,
            pathParameters: {'organizerId': id},
          );
        case OrganizerAction.payments:
          await open(context, id, Routes.hostOrganizerPaymentsScreen);
        case OrganizerAction.sales:
          await open(context, id, Routes.hostOrganizerSalesScreen);
        case OrganizerAction.memberships:
          await open(context, id, Routes.hostOrganizerMembershipsScreen);
        case OrganizerAction.bill:
          await open(context, id, Routes.hostOrganizerBillScreen);
        case OrganizerAction.team:
          await open(context, id, Routes.hostOrganizerTeamScreen);
        case OrganizerAction.whatsapp:
          await context.pushNamed<void>(
            Routes.hostOrganizerMessagingScreen.name,
            pathParameters: {'organizerId': id},
          );
        case OrganizerAction.agents:
          openPart(context, id, 'agents');
        case OrganizerAction.webAddress:
          openPart(context, id, 'webAddress');
        case OrganizerAction.settings:
          openPart(context, id, 'settings');
        case OrganizerAction.help:
          openPart(context, id, 'help');
      }
    }

    final l10n = context.l10n;
    final read = ref.watch(hostOrganizerScopeProvider());
    final scope = read.scope;
    final organizer =
        scope?.organizers
            .where((item) => item.id == widget.initialOrganizerId)
            .firstOrNull ??
        scope?.organizer;
    final state = scope == null || organizer == null
        ? null
        : ref.watch(
            organizerTabControllerProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          );
    final Widget body;
    if (organizer == null || state == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else {
      body = OrganizerBody(
        state: state,
        linkNotCopied: _uncopiedLinkOf == organizer.id,
        onAction: (action) => unawaited(act(context, organizer, action)),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: organizer?.name ?? l10n.hostNavigationOrganizer,
          status: state == null
              ? null
              : state.pageLive
              ? l10n.hostOrganizerTabPageLive
              : l10n.hostOrganizerTabPageNotLive,
          actions: [
            // With no organizer yet, Settings still holds the account: help,
            // terms, privacy, deleting the account and signing out.
            if (scope != null && organizer == null)
              CatchIconAction.toolbar(
                key: const ValueKey<String>('organizer-settings'),
                icon: CatchIcons.settings,
                tooltip: l10n.hostOrganizerRowSettings,
                onPressed: () => context.pushNamed(
                  Routes.hostOrganizerScreen.name,
                  queryParameters: const {'tab': 'settings'},
                ),
              ),
            if (organizer != null && state != null) ...[
              if (state.has(OrganizerPermission.page))
                CatchIconAction.toolbar(
                  key: const ValueKey<String>('organizer-edit-page'),
                  icon: CatchIcons.edit,
                  tooltip: l10n.hostOrganizerPageEdit,
                  onPressed: () => unawaited(
                    act(context, organizer, OrganizerAction.editPage),
                  ),
                ),
              if (state.pageLive && state.hasLink)
                CatchIconAction.toolbar(
                  key: const ValueKey<String>('organizer-copy-link'),
                  icon: CatchIcons.platformShare(),
                  tooltip: l10n.hostOrganizerTabCopyLink,
                  onPressed: () => unawaited(
                    act(context, organizer, OrganizerAction.copyLink),
                  ),
                ),
            ],
          ],
        ),
        body: body,
      ),
    );
  }
}

/// What an organizer screen shows before it has an organizer: the loading
/// shape, sign-in, a read error, or the first organizer to create.
class HostOrganizerScopeBody extends StatelessWidget {
  const HostOrganizerScopeBody({
    super.key,
    required this.gap,
    required this.error,
    required this.onRetry,
  });

  /// Null once the account is read but runs no organizer on this screen.
  final HostOrganizerScopeGap? gap;
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = this.error;
    if (gap == HostOrganizerScopeGap.loading) {
      return const OrganizerLoadingBody();
    }
    return CatchDataBody<void>(
      data: switch (gap) {
        HostOrganizerScopeGap.authError when error != null => catchDataFailed(
          context,
          error,
          failed: l10n.hostAccountFailed,
          errorContext: AppErrorContext.auth,
          onRetry: onRetry,
        ),
        HostOrganizerScopeGap.organizersError when error != null =>
          catchDataFailed(
            context,
            error,
            failed: l10n.hostOrganizerFailed,
            errorContext: AppErrorContext.organizer,
            onRetry: onRetry,
          ),
        null => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.people,
            title: l10n.hostsHostOrganizersScaffoldTitleNoHostOrganizersYet,
            message: l10n.hostsHostOrganizersScaffoldBodyCreateAOrganizerOr,
            actions: [
              CatchButton(
                label: l10n.hostsHostOrganizersScaffoldLabelCreateOrganizer,
                leading: CatchIcon(CatchIcons.add),
                onPressed: () =>
                    context.pushNamed(Routes.hostCreateOrganizerScreen.name),
              ),
            ],
          ),
        ),
        _ => CatchData.failed(
          CatchErrorState(
            icon: CatchIcons.locked,
            title: l10n.hostsHostAuthRequiredScreenTitleSignInRequired,
            message: l10n.hostsHostAuthRequiredScreenMessageSignInToManage,
            actions: [
              CatchButton(
                label: l10n.hostsHostAuthRequiredScreenVisiblecopySignIn,
                onPressed: () => hostSwitchTo(context, Routes.authScreen),
              ),
            ],
          ),
        ),
      },
      sample: null,
      sectionsBuilder: (_) => const [],
    );
  }
}
