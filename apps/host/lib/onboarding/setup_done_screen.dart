import 'dart:async';

import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/onboarding/setup_done_body.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_organizers/organizers.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Done: listens to the new page for its name, whether it is published and
/// its public address. Copy puts the address on the clipboard; the Next rows
/// and Create your first event open their host routes; Close goes to Today.
class HostSetupDoneScreen extends ConsumerStatefulWidget {
  const HostSetupDoneScreen({
    super.key,
    required this.organizerId,
    required this.fallbackName,
  });

  final String organizerId;

  /// The name typed in setup, until the page is read.
  final String fallbackName;

  @override
  ConsumerState<HostSetupDoneScreen> createState() =>
      _HostSetupDoneScreenState();
}

class _HostSetupDoneScreenState extends ConsumerState<HostSetupDoneScreen> {
  var _copied = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final organizer = catchAsyncStateFromAsyncValue(
      ref.watch(watchOrganizerProvider(widget.organizerId)),
    ).value;
    final page = organizer?.publicPage;
    final live = page == null
        ? null
        : page.publishStatus == OrganizerPublicPagePublishStatus.published;
    // A page nobody can open yet has no link to give away.
    final path = live ?? false ? page?.canonicalPath : null;
    final url = path == null ? null : AppConfig.publicSiteUrl.resolve(path);
    final link = url?.toString();
    // A brand moment: the page going live speaks in the brand voice.
    return CatchRoot(
      register: CatchRegister.app,
      child: CatchScreen(
        key: const ValueKey<String>('host-setup-done'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.moment,
          back: CatchTopBarBack(
            label: l10n.hostOnboardingDoneClose,
            close: true,
            onPressed: () => hostSwitchTo(
              context,
              Routes.hostTodayScreen,
              query: {'organizerId': widget.organizerId},
            ),
          ),
        ),
        body: HostSetupDoneBody(
          name: organizer?.name ?? widget.fallbackName,
          live: live,
          link: url == null ? null : '${url.host}${url.path}',
          copied: _copied,
          onCopy: link == null
              ? null
              : () {
                  unawaited(
                    ref.read(clipboardControllerProvider).copyText(link),
                  );
                  setState(() => _copied = true);
                },
          onNextStep: _openNextStep,
        ),
        dock: CatchDock(
          primary: CatchDockAction(
            key: const ValueKey<String>('host-setup-create-event'),
            label: l10n.hostOnboardingDoneCreateEvent,
            onPressed: () => context.pushNamed(
              Routes.hostCreateEventScreen.name,
              pathParameters: {'organizerId': widget.organizerId},
              extra: organizer == null
                  ? null
                  : HostCreateEventRouteArguments(initialOrganizer: organizer),
            ),
          ),
        ),
      ),
    );
  }

  void _openNextStep(HostSetupNextStep step) {
    final organizerId = widget.organizerId;
    switch (step) {
      case HostSetupNextStep.instagramBio:
        context.pushNamed(
          Routes.hostOrganizerScreen.name,
          queryParameters: {'organizerId': organizerId},
        );
      case HostSetupNextStep.team:
        context.pushNamed(
          Routes.hostOrganizerTeamScreen.name,
          queryParameters: {'organizerId': organizerId},
        );
      case HostSetupNextStep.rehearse:
        context.pushNamed(
          Routes.hostEventRehearsalStartScreen.name,
          pathParameters: {'organizerId': organizerId},
        );
    }
  }
}
