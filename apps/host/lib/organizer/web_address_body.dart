import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What the owner is waiting for on the web address screen.
enum WebAddressTask { add, check, remove }

enum _AddressField { hostname }

final _limits = <Object, CatchFieldLimits>{
  _AddressField.hostname: CatchContractConstraints
      .requestOrganizerDomainCallablePayloadHostname
      .limits,
};

/// Asks for the address the owner bought.
class WebAddressAddBody extends StatelessWidget {
  const WebAddressAddBody({
    super.key,
    required this.value,
    required this.busy,
    required this.onChanged,
    this.error,
  });

  final String value;
  final bool busy;
  final ValueChanged<String> onChanged;

  /// Why the address was refused.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchFormScope(
          limits: _limits,
          child: CatchTextField(
            key: const ValueKey<String>('web-address-field'),
            field: _AddressField.hostname,
            label: l10n.hostWebAddressField,
            mode: CatchTextFieldMode.web,
            value: value,
            example: l10n.hostWebAddressFieldExample,
            help: l10n.hostWebAddressFieldHelp,
            onChanged: busy ? null : onChanged,
          ),
        ),
        if (error case final error?)
          CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
      ],
    );
  }
}

/// What to add where the address was bought, under the title card that says
/// where it stands ([WebAddressTitleCard]).
class WebAddressStandingBody extends StatelessWidget {
  const WebAddressStandingBody({
    super.key,
    required this.address,
    required this.canManage,
    required this.onRemove,
    required this.onCopy,
    this.task,
    this.error,
    this.copyFailure,
  });

  final OrganizerWebAddress address;
  final bool canManage;
  final VoidCallback onRemove;
  final ValueChanged<String> onCopy;
  final WebAddressTask? task;
  final String? error;

  /// The value that could not be copied, and why.
  final ({String value, Object error})? copyFailure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        if (error case final error?)
          CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
        if (address.status != WebAddressStatus.paused)
          WebAddressRecordsSection(
            address: address,
            onCopy: onCopy,
            copyFailure: copyFailure,
          ),
        if (canManage && address.status != WebAddressStatus.paused)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CatchButton(
              key: const ValueKey<String>('web-address-remove'),
              label: l10n.hostWebAddressRemove,
              variant: CatchButtonVariant.quiet,
              status: task == WebAddressTask.remove
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: task != null ? null : onRemove,
            ),
          ),
      ],
    );
  }
}

/// Where the address stands, what it waits for and what the owner can do about
/// it. Without an address, what the page is for.
class WebAddressTitleCard extends StatelessWidget {
  const WebAddressTitleCard({
    super.key,
    required this.address,
    required this.canManage,
    required this.onCheck,
    required this.onAddAnother,
    required this.onOpen,
    this.task,
  });

  final OrganizerWebAddress? address;
  final bool canManage;
  final VoidCallback onCheck;
  final VoidCallback onAddAnother;
  final ValueChanged<Uri> onOpen;
  final WebAddressTask? task;

  @override
  Widget build(BuildContext context) {
    final address = this.address;
    final l10n = context.l10n;
    if (address == null) {
      return CatchTitleCard(line: l10n.hostWebAddressIntro);
    }
    final liveUrl = address.liveUrl;
    final settled = switch (address.status) {
      WebAddressStatus.live ||
      WebAddressStatus.paused ||
      WebAddressStatus.ended => true,
      _ => address.problem == WebAddressProblem.review,
    };
    const day = AppTimeFormatters.monthDay;
    final tone = switch (address.status) {
      WebAddressStatus.live => CatchBadgeTone.success,
      WebAddressStatus.stopped ||
      WebAddressStatus.paused ||
      WebAddressStatus.failed => CatchBadgeTone.danger,
      WebAddressStatus.waiting ||
      WebAddressStatus.settingUp ||
      WebAddressStatus.ended => CatchBadgeTone.neutral,
    };
    final next = switch (address.problem) {
      WebAddressProblem.ownershipMissing => l10n.hostWebAddressNoOwnership,
      WebAddressProblem.routingMissing => l10n.hostWebAddressNoRouting(
        address: address.hostname,
      ),
      WebAddressProblem.routingElsewhere => l10n.hostWebAddressElsewhere(
        address: address.hostname,
      ),
      WebAddressProblem.behindProxy => l10n.hostWebAddressProxy,
      WebAddressProblem.certificateBlocked => l10n.hostWebAddressCertificate,
      WebAddressProblem.provider => l10n.hostWebAddressProvider,
      WebAddressProblem.tooLate => l10n.hostWebAddressTooLate,
      WebAddressProblem.review => l10n.hostWebAddressReview,
      WebAddressProblem.paused => l10n.hostWebAddressPausedBody,
      null => switch (address.status) {
        WebAddressStatus.live => l10n.hostWebAddressLiveBody,
        WebAddressStatus.settingUp => l10n.hostWebAddressSettingUpBody,
        WebAddressStatus.paused => l10n.hostWebAddressPausedBody,
        WebAddressStatus.ended => l10n.hostWebAddressEndedBody,
        _ => l10n.hostWebAddressWaitingBody,
      },
    };
    final by = switch (address.status) {
      WebAddressStatus.waiting => switch (address.addBy) {
        final by? => l10n.hostWebAddressAddBy(date: day(by)),
        null => null,
      },
      WebAddressStatus.stopped => switch (address.removedAt) {
        final by? => l10n.hostWebAddressFixBy(date: day(by)),
        null => null,
      },
      _ => null,
    };
    return CatchTitleCard(
      meta: CatchBadge(
        label: webAddressStatusText(l10n, address.status),
        tone: tone,
        dot: true,
      ),
      line: [next, ?by].join(' '),
      actions: [
        if (liveUrl != null)
          CatchButton(
            key: const ValueKey<String>('web-address-open'),
            label: l10n.hostWebAddressOpen,
            variant: CatchButtonVariant.secondary,
            onPressed: () => onOpen(Uri.parse(liveUrl)),
          ),
        if (address.status == WebAddressStatus.ended)
          CatchButton(
            key: const ValueKey<String>('web-address-another'),
            label: l10n.hostWebAddressAddAnother,
            variant: CatchButtonVariant.secondary,
            onPressed: onAddAnother,
          ),
        if (canManage && !settled)
          CatchButton(
            key: const ValueKey<String>('web-address-check'),
            label: l10n.hostWebAddressCheck,
            status: task == WebAddressTask.check
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: task != null ? null : onCheck,
          ),
      ],
    );
  }
}

/// What to add where the address was bought, each part with its own Copy.
class WebAddressRecordsSection extends StatelessWidget {
  const WebAddressRecordsSection({
    super.key,
    required this.address,
    required this.onCopy,
    this.copyFailure,
  });

  final OrganizerWebAddress address;
  final ValueChanged<String> onCopy;
  final ({String value, Object error})? copyFailure;

  /// The name as most providers ask for it: without the address it is under.
  String _shortName(WebAddressRecord record) {
    final under = '.${address.registrableDomain}';
    return record.name.endsWith(under)
        ? record.name.substring(0, record.name.length - under.length)
        : record.name;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        // Once it is removed, the notice above says to delete these.
        if (address.status != WebAddressStatus.ended)
          CatchText(
            address.status == WebAddressStatus.live
                ? l10n.hostWebAddressKeepRecords(
                    domain: address.registrableDomain,
                  )
                : l10n.hostWebAddressAddRecords(
                    domain: address.registrableDomain,
                  ),
            tone: CatchTextTone.secondary,
          ),
        for (final record in address.records)
          CatchSection(
            key: ValueKey<String>('web-address-record-${record.type.name}'),
            title: switch (record.type) {
              WebAddressRecordType.cname => l10n.hostWebAddressRecordCname,
              WebAddressRecordType.txt => l10n.hostWebAddressRecordTxt,
              WebAddressRecordType.forward => l10n.hostWebAddressRecordForward,
            },
            children: [
              for (final (part, label, value) in [
                if (record.type == WebAddressRecordType.forward) ...[
                  ('name', l10n.hostWebAddressFrom, record.name),
                  ('value', l10n.hostWebAddressTo, record.value),
                ] else ...[
                  ('name', l10n.hostWebAddressName, _shortName(record)),
                  ('value', l10n.hostWebAddressValue, record.value),
                ],
              ]) ...[
                if (copyFailure case (
                  value: final failed,
                  :final error,
                ) when failed == value)
                  CatchLocalizedErrorBanner(error),
                CatchFactRow(
                  key: ValueKey<String>(
                    'web-address-${record.type.name}-$part',
                  ),
                  label: label,
                  value: value,
                  action: CatchRowEndAction(
                    label: l10n.hostWebAddressCopy,
                    semanticLabel: l10n.hostWebAddressCopyPart(part: label),
                    onPressed: () => onCopy(value),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

/// Where the address stands, in a word or two.
String webAddressStatusText(AppLocalizations l10n, WebAddressStatus status) =>
    switch (status) {
      WebAddressStatus.waiting => l10n.hostWebAddressWaiting,
      WebAddressStatus.settingUp => l10n.hostWebAddressSettingUp,
      WebAddressStatus.live => l10n.hostWebAddressLive,
      WebAddressStatus.stopped => l10n.hostWebAddressStopped,
      WebAddressStatus.paused => l10n.hostWebAddressPaused,
      WebAddressStatus.failed => l10n.hostWebAddressFailed,
      WebAddressStatus.ended => l10n.hostWebAddressEnded,
    };
