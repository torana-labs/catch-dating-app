import 'dart:async';

import 'package:catch_dating_app/contexts/bookings/domain/event_check_in_qr_payload.dart';
import 'package:catch_dating_app/contexts/events/data/event_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/hosts/events/access/door_poster_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// The venue check-in QR for a night that runs on the web runtime, with a
/// button that shares the runtime link and one that opens the join-only door
/// poster. It watches [eventVenueSessionProvider] (the `createEventVenueSession`
/// token the QR carries) and shares through the platform share sheet.
class HostEventCheckInQrSection extends ConsumerStatefulWidget {
  const HostEventCheckInQrSection({super.key, required this.event});

  final Event event;

  @override
  ConsumerState<HostEventCheckInQrSection> createState() =>
      _HostEventCheckInQrSectionState();
}

String hostEventVenueQrData({
  required Event event,
  required String venueSessionToken,
}) => EventVenueSessionQrPayload(
  eventId: event.id,
  venueSessionToken: venueSessionToken,
).encode(runtimeJoinUri: event.runtimeJoinUri());

class _HostEventCheckInQrSectionState
    extends ConsumerState<HostEventCheckInQrSection> {
  bool _sharing = false;

  Future<void> _shareRuntimeLink(Uri runtimeLink) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      // provider-graph: ownership-widget-async:_HostEventCheckInQrSectionState._shareRuntimeLink:await:externalShareControllerProvider.shareText watch CAT156 -- Existing bounded review signal at _HostEventCheckInQrSectionState._shareRuntimeLink (await:externalShareControllerProvider.shareText). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await ref
          .read(externalShareControllerProvider)
          .shareText(
            subject:
                context.l10n.hostsHostEventAttendancePanelRuntimeShareSubject,
            text: context.l10n.hostsHostEventAttendancePanelRuntimeShareText(
              runtimeUrl: runtimeLink.toString(),
            ),
          );
      if (mounted) {
        showCatchNotice(
          context,
          context.l10n.hostsHostEventAttendancePanelRuntimeShareReady,
        );
      }
    } catch (error) {
      if (mounted) showCatchNoticeError(context, error);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final runtimeLink = widget.event.runtimeJoinUri();
    final venueSessionAsync = ref.watch(
      eventVenueSessionProvider(widget.event.id),
    );
    return CatchStack(
      align: CatchStackAlign.start,
      children: [
        venueSessionAsync.when(
          data: (session) => CatchSurface(
            block: CatchSurfaceBlock.floating,
            padding: CatchSurfacePadding.sm,
            child: QrImageView(
              key: ValueKey('host_event_live_qr_${session.expiresAtMillis}'),
              data: hostEventVenueQrData(
                event: widget.event,
                venueSessionToken: session.venueSessionToken,
              ),
              size: CatchLayout.eventSuccessVenueQrExtent,
              padding: EdgeInsets.zero,
              backgroundColor: CatchTokens.editorialWhite,
            ),
          ),
          loading: () => const SizedBox.square(
            dimension: CatchLayout.eventSuccessVenueQrExtent,
            child: CatchLoadingIndicator(),
          ),
          error: (error, _) => CatchLocalizedErrorState(
            error,
            onRetry: () =>
                ref.invalidate(eventVenueSessionProvider(widget.event.id)),
            mode: CatchErrorStateMode.inline,
          ),
        ),
        if (runtimeLink != null) ...[
          CatchButton(
            label: context.l10n.hostsHostEventAttendancePanelRuntimeShareLabel,
            leading: CatchIcon(CatchIcons.share),
            size: CatchButtonSize.md,
            variant: CatchButtonVariant.secondary,
            status: _sharing
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: _sharing ? null : () => _shareRuntimeLink(runtimeLink),
          ),
          CatchButton(
            key: const ValueKey('host_event_door_poster'),
            label: context.l10n.hostsDoorPosterAction,
            leading: CatchIcon(CatchIcons.qrCode),
            size: CatchButtonSize.md,
            variant: CatchButtonVariant.secondary,
            onPressed: () => unawaited(
              showHostDoorPoster(
                context,
                eventName: widget.event.name,
                joinLink: runtimeLink,
                share: ref.read(externalShareControllerProvider),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
