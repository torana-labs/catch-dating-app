import 'dart:async';

import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Help: the guides, the terms, the privacy policy and which version this is.
/// Each opens on the website, and one that is not set up is not shown. It
/// needs no organizer, so someone new can read them too.
class OrganizerHelpScreen extends ConsumerStatefulWidget {
  const OrganizerHelpScreen({super.key, this.initialOrganizerId});

  final String? initialOrganizerId;

  @override
  ConsumerState<OrganizerHelpScreen> createState() =>
      _OrganizerHelpScreenState();
}

class _OrganizerHelpScreenState extends ConsumerState<OrganizerHelpScreen> {
  bool _opening = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final version = catchAsyncStateFromAsyncValue(
      ref.watch(appPackageInfoProvider),
    ).value?.version;
    final links = CatchFilled.of([
      if (AppConfig.helpUrl case final url?)
        (
          id: 'guides',
          title: l10n.hostOrganizerSettingsGuides,
          note: l10n.hostOrganizerHelpGuidesNote,
          url: url,
        ),
      if (AppConfig.termsUrl case final url?)
        (
          id: 'terms',
          title: l10n.hostOrganizerSettingsTerms,
          note: null,
          url: url,
        ),
      if (AppConfig.privacyPolicyUrl case final url?)
        (
          id: 'privacy',
          title: l10n.hostOrganizerSettingsPrivacy,
          note: null,
          url: url,
        ),
    ]);
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-help-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerRowHelp,
          back: CatchTopBarBack(
            label: l10n.hostOrganizerBack,
            onPressed: () => context.goNamed(
              Routes.hostOrganizerScreen.name,
              queryParameters: {'organizerId': ?widget.initialOrganizerId},
            ),
          ),
        ),
        body: CatchPageBody.screen(
          gap: CatchPageBodyGap.tight,
          children: [
            // The app ships with these, so none means they did not arrive.
            if (links == null)
              CatchSection.failed(
                container: CatchSectionVariant.menu,
                message: l10n.loadFailedHelp,
                retryLabel: l10n.sharedActionTryAgain,
                onRetry: () => setState(() {}),
              )
            else
              CatchSection(
                container: CatchSectionVariant.menu,
                children: [
                  for (final link in links)
                    CatchIndexRow(
                      key: ValueKey<String>('help-row-${link.id}'),
                      title: link.title,
                      subtitle: link.note,
                      end: const CatchRowEnd.opens(),
                      onTap: _opening ? null : () => unawaited(_open(link.url)),
                    ),
                ],
              ),
            if (version != null)
              CatchText(
                l10n.hostOrganizerHelpVersion(version: version),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(Uri uri) async {
    if (_opening) return;
    setState(() => _opening = true);
    var opened = false;
    try {
      // provider-graph: ownership-widget-async:_OrganizerHelpScreenState._open:await:externalLinkControllerProvider.openExternal watch CAT156 -- Opening an external link through the platform link controller; the widget holds only a local opening flag to stop double taps. Mechanical launcher feedback.
      opened = await ref.read(externalLinkControllerProvider).openExternal(uri);
    } on Object {
      // The notice below is the visible result of a failed launch.
    } finally {
      if (mounted) setState(() => _opening = false);
    }
    if (!opened && mounted) {
      showCatchNotice(
        context,
        context.l10n.safetySettingsScreenExternalLinkOpenFailed,
      );
    }
  }
}
