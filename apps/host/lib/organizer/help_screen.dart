import 'dart:async';

import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Help: the guides, the terms, the privacy policy and which version this is.
/// Each opens on the website, and one that is not set up is not shown. It
/// needs no organizer, so someone new can read them too.
class OrganizerHelpScreen extends ConsumerStatefulWidget {
  const OrganizerHelpScreen({super.key});

  @override
  ConsumerState<OrganizerHelpScreen> createState() =>
      _OrganizerHelpScreenState();
}

class _OrganizerHelpScreenState extends ConsumerState<OrganizerHelpScreen> {
  /// The link that is opening, and the last one that didn't open.
  String? _opening;
  String? _failed;

  /// The link that did not open.
  String? _failed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final version = catchAsyncStateFromAsyncValue(
      ref.watch(appPackageInfoProvider),
    ).value?.version;
    final links = [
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
    ];
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-help-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerRowHelp,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: CatchPageBody.sections([
          CatchSection(
            empty: l10n.hostOrganizerHelpEmpty,
            footer: version == null
                ? null
                : CatchText(
                    l10n.hostOrganizerHelpVersion(version: version),
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
            children: [
              for (final (:id, :title, :note, :url) in links) ...[
                if (id == _failed)
                  CatchNotice.inline(
                    body: l10n.safetySettingsScreenExternalLinkOpenFailed,
                    tone: CatchNoticeTone.danger,
                  ),
                CatchLinkRow(
                  key: ValueKey<String>('help-row-$id'),
                  title: title,
                  support: note,
                  busy: id == _opening,
                  onTap: _opening == null
                      ? () => unawaited(_open(id, url))
                      : null,
                ),
              ],
            ],
          ),
        ]),
      ),
    );
  }

  Future<void> _open(String id, Uri uri) async {
    setState(() {
      _opening = id;
      _failed = null;
    });
    var opened = false;
    try {
      // provider-graph: ownership-widget-async:_OrganizerHelpScreenState._open:await:externalLinkControllerProvider.openExternal watch CAT156 -- Opening an external link through the platform link controller; the widget holds only which link is opening, so its row can't be tapped twice. Mechanical launcher feedback.
      opened = await ref.read(externalLinkControllerProvider).openExternal(uri);
    } on Object {
      // The notice over the row is the visible result of a failed launch.
    }
    if (!mounted) return;
    setState(() {
      _opening = null;
      _failed = opened ? null : id;
    });
  }
}
