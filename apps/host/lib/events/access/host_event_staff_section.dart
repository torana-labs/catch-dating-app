import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/events/access/host_event_staff_controller.dart';
import 'package:catch_host_app/events/access/host_event_staff_grant_sheet.dart';
import 'package:catch_host_app/events/access/staff_phone.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Temporary event staff on the event's door screen: the host grants a phone
/// number door access for a set window, copies the operator workspace link,
/// and revokes active access. [hostEventStaffControllerProvider] reads and
/// changes the list; the server owns every grant.
class HostEventStaffSection extends ConsumerStatefulWidget {
  const HostEventStaffSection({
    super.key,
    required this.organizerId,
    required this.eventId,
  });

  final String organizerId;
  final String eventId;

  @override
  ConsumerState<HostEventStaffSection> createState() =>
      _HostEventStaffSectionState();
}

class _HostEventStaffSectionState extends ConsumerState<HostEventStaffSection> {
  AsyncValue<HostEventStaffList> _staff = const AsyncLoading();

  /// The changes on their way and why the last ones failed, by whose Remove was
  /// pressed; null for adding someone. One waits for the one before it.
  final _changing = <String?>{};
  final _failures = <String?, Object>{};

  /// The organizer's own country code, for a new person's number.
  String? _dialCode;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Kept while the section shows, so its changes stay in one line.
    ref.watch(hostEventStaffControllerProvider);
    _dialCode = staffDialCode(
      catchAsyncStateFromAsyncValue(
        ref.watch(watchOrganizerProvider(widget.organizerId)),
      ).value,
    );
    final copyError = failedMutationError(
      ref.watch(HostEventStaffController.copyLinkMutation),
    );
    final staff = catchAsyncStateFromAsyncValue(_staff);
    final error = staff.error;
    final loading = !staff.hasData && error == null;
    final event = catchAsyncStateFromAsyncValue(
      ref.watch(watchEventProvider(widget.eventId)),
    ).value;
    String ends(HostEventStaffMember member) {
      final at = event?.localTime(member.expiresAt) ?? member.expiresAt;
      return '${AppTimeFormatters.weekdayDayMonth(at)}, '
          '${AppTimeFormatters.time(at)}';
    }

    final members = loading
        ? _sample
        : _activeFirst(staff.value?.members ?? const []);
    return CatchStack(
      children: [
        if (copyError != null) CatchLocalizedErrorBanner(copyError),
        CatchSection(
          title: l10n.hostsEventStaffTitle,
          action: CatchSectionAction(
            label: l10n.hostsEventStaffCopyLink,
            onPressed: () => unawaited(_copyLink()),
          ),
          dividers: error == null
              ? CatchSectionPlacement.between
              : CatchSectionPlacement.spaced,
          more: loading
              ? null
              : CatchSectionMore(
                  key: const ValueKey<String>('host-event-staff-add'),
                  label: l10n.hostsEventStaffAdd,
                  onPressed: () => unawaited(_grant()),
                  status: _changing.contains(null)
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  error: switch (_failures[null]) {
                    final error? => appErrorMessage(
                      error,
                      l10n: l10n,
                      context: AppErrorContext.event,
                    ),
                    _ => null,
                  },
                ),
          children: [
            if (error != null)
              CatchLocalizedErrorBanner(
                error,
                title: l10n.hostEventStaffFailed,
                context: AppErrorContext.event,
                onRetry: _reload,
              )
            else if (members.isEmpty)
              CatchText(
                l10n.hostsEventStaffEmptyMessage,
                tone: CatchTextTone.secondary,
              )
            else
              for (final member in members) ...[
                if (_failures[member.uid] case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                CatchSkeleton.content(
                  key: ValueKey(member.uid),
                  enabled: loading,
                  child: CatchPersonRow(
                    name: member.displayName,
                    badge: _badge(context, member),
                    support: [
                      l10n.hostsEventStaffPhoneEnding(
                        digits: member.phoneLastFour,
                      ),
                      if (member.status != HostEventStaffStatus.revoked)
                        l10n.hostsEventStaffExpires(date: ends(member)),
                    ].join(' · '),
                    action: member.status == HostEventStaffStatus.active
                        ? CatchRowEndAction(
                            label: l10n.hostsEventStaffRevoke,
                            busy: _changing.contains(member.uid),
                            onPressed: () => unawaited(_revoke(member)),
                          )
                        : null,
                  ),
                ),
              ],
          ],
        ),
      ],
    );
  }

  void _reload() {
    setState(() => _staff = const AsyncLoading());
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      // provider-graph: ownership-widget-async:_HostEventStaffSectionState._load:await:hostEventStaffControllerProvider.list watch CAT156 -- Existing bounded review signal at _HostEventStaffSectionState._load (await:hostEventStaffControllerProvider.list). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      final list = await ref
          .read(hostEventStaffControllerProvider)
          .list(organizerId: widget.organizerId, eventId: widget.eventId);
      if (mounted) setState(() => _staff = AsyncData(list));
    } catch (error, stackTrace) {
      if (mounted) setState(() => _staff = AsyncError(error, stackTrace));
    }
  }

  Future<void> _grant() async {
    if (_changing.contains(null)) return;
    final request = await showCatchBottomSheet<HostEventStaffGrantInput>(
      context: context,
      builder: (_) => HostEventStaffGrantSheet(dialCode: _dialCode),
    );
    if (request == null || !mounted) return;
    setState(() {
      _changing.add(null);
      _failures.clear();
    });
    try {
      // provider-graph: ownership-widget-async:_HostEventStaffSectionState._grant:await:hostEventStaffControllerProvider.grant watch CAT156 -- Existing bounded review signal at _HostEventStaffSectionState._grant (await:hostEventStaffControllerProvider.grant). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      final list = await ref
          .read(hostEventStaffControllerProvider)
          .grant(
            eventId: widget.eventId,
            phoneNumber: request.phoneNumber,
            window: request.window,
          );
      if (!mounted) return;
      setState(() => _staff = AsyncData(list));
      await _copyLink();
    } catch (error) {
      _fail(null, error);
    } finally {
      if (mounted) setState(() => _changing.remove(null));
    }
  }

  Future<void> _revoke(HostEventStaffMember member) async {
    if (_changing.contains(member.uid)) return;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: context.l10n.hostsEventStaffRevokeTitle(name: member.displayName),
      message: context.l10n.hostsEventStaffRevokeMessage(
        name: member.displayName,
      ),
      confirmLabel: context.l10n.hostsEventStaffRevoke,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _changing.add(member.uid);
      _failures.clear();
    });
    try {
      // provider-graph: ownership-widget-async:_HostEventStaffSectionState._revoke:await:hostEventStaffControllerProvider.revoke watch CAT156 -- Existing bounded review signal at _HostEventStaffSectionState._revoke (await:hostEventStaffControllerProvider.revoke). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      final list = await ref
          .read(hostEventStaffControllerProvider)
          .revoke(eventId: widget.eventId, member: member);
      if (mounted) setState(() => _staff = AsyncData(list));
    } catch (error) {
      _fail(member.uid, error);
    } finally {
      if (mounted) setState(() => _changing.remove(member.uid));
    }
  }

  /// Says over what was pressed why it did not go through.
  void _fail(String? uid, Object error) {
    if (mounted) setState(() => _failures[uid] = error);
  }

  Future<void> _copyLink() async {
    final link = AppDeepLinks.hostOperatorEvent(widget.eventId).toString();
    try {
      await HostEventStaffController.copyLinkMutation.run(
        ref,
        (tx) => tx.get(clipboardControllerProvider).copyText(link),
      );
    } on Object {
      // The section says why, over the link.
      return;
    }
    if (!mounted) return;
    showCatchNotice(
      context,
      context.l10n.hostsEventStaffLinkCopied,
      tone: CatchNoticeTone.success,
    );
  }
}

/// Who has the door now, then those whose time is up, then those removed.
List<HostEventStaffMember> _activeFirst(List<HostEventStaffMember> members) => [
  for (final status in const [
    HostEventStaffStatus.active,
    HostEventStaffStatus.expired,
    HostEventStaffStatus.revoked,
  ])
    for (final member in members)
      if (member.status == status) member,
];

/// Three people of the usual shape, drawn grey while the list loads.
final _sample = [
  for (var index = 0; index < 3; index++)
    HostEventStaffMember(
      uid: 'loading-$index',
      displayName: CatchSkeleton.samplePersonName,
      phoneLastFour: '0000',
      status: HostEventStaffStatus.active,
      expiresAt: DateTime(2026),
      revision: 0,
    ),
];

/// Whether access is over, or that they came to give marks.
CatchIndexRowBadge? _badge(BuildContext context, HostEventStaffMember member) {
  if (member.status == HostEventStaffStatus.active) {
    return member.isJudge
        ? CatchIndexRowBadge(label: context.l10n.hostMatchesJudgeBadge)
        : null;
  }
  return CatchIndexRowBadge(
    label: _statusLabel(context, member.status),
    tone: member.status == HostEventStaffStatus.expired
        ? CatchBadgeTone.warning
        : CatchBadgeTone.neutral,
  );
}

String _statusLabel(BuildContext context, HostEventStaffStatus status) =>
    switch (status) {
      HostEventStaffStatus.active => context.l10n.hostsEventStaffStatusActive,
      HostEventStaffStatus.revoked => context.l10n.hostsEventStaffStatusRevoked,
      HostEventStaffStatus.expired => context.l10n.hostsEventStaffStatusExpired,
    };
