import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// What the owner is waiting for on the web address screen.
enum WebAddressTask { add, check, remove }

/// Asks for the address the owner bought.
class WebAddressAddBody extends StatelessWidget {
  const WebAddressAddBody({
    super.key,
    required this.controller,
    required this.busy,
    required this.onChanged,
    this.error,
  });

  final TextEditingController controller;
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
        CatchText(l10n.hostWebAddressIntro, tone: CatchTextTone.secondary),
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('web-address-field'),
            copy: catchFieldCopy(l10n),
            title: l10n.hostWebAddressField,
            contract: CatchContractConstraints
                .requestOrganizerDomainCallablePayloadHostname,
            controller: controller,
            placeholder: l10n.hostWebAddressFieldExample,
            helperText: l10n.hostWebAddressFieldHelp,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            states: {if (busy) WidgetState.disabled},
            onChanged: onChanged,
          ),
        ),
        if (error case final error?) CatchBanner.error(message: error),
      ],
    );
  }
}

/// Where the address stands, what to add where it was bought, and what the
/// owner can do next.
class WebAddressStandingBody extends StatelessWidget {
  const WebAddressStandingBody({
    super.key,
    required this.address,
    required this.canManage,
    required this.onCheck,
    required this.onRemove,
    required this.onAddAnother,
    required this.onOpen,
    required this.onCopy,
    this.task,
    this.error,
  });

  final OrganizerWebAddress address;
  final bool canManage;
  final VoidCallback onCheck;
  final VoidCallback onRemove;

  /// Leaves a removed address behind.
  final VoidCallback onAddAnother;
  final ValueChanged<Uri> onOpen;
  final ValueChanged<String> onCopy;
  final WebAddressTask? task;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final liveUrl = address.liveUrl;
    final busy = task != null;
    final settled = switch (address.status) {
      WebAddressStatus.live ||
      WebAddressStatus.paused ||
      WebAddressStatus.ended => true,
      _ => address.problem == WebAddressProblem.review,
    };
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        WebAddressNotice(address: address),
        if (error case final error?) CatchBanner.error(message: error),
        if (address.status != WebAddressStatus.paused)
          WebAddressRecordsSection(address: address, onCopy: onCopy),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          wrap: true,
          children: [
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
                onPressed: busy ? null : onCheck,
              ),
            if (canManage && address.status != WebAddressStatus.paused)
              CatchButton(
                key: const ValueKey<String>('web-address-remove'),
                label: l10n.hostWebAddressRemove,
                variant: CatchButtonVariant.quiet,
                status: task == WebAddressTask.remove
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: busy ? null : onRemove,
              ),
          ],
        ),
      ],
    );
  }
}

/// One sentence on where the address stands and what it waits for.
class WebAddressNotice extends StatelessWidget {
  const WebAddressNotice({super.key, required this.address});

  final OrganizerWebAddress address;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final day = DateFormat.MMMd(l10n.localeName);
    final (title, tone) = switch (address.status) {
      WebAddressStatus.waiting => (
        l10n.hostWebAddressWaiting,
        CatchNoticeTone.neutral,
      ),
      WebAddressStatus.settingUp => (
        l10n.hostWebAddressSettingUp,
        CatchNoticeTone.neutral,
      ),
      WebAddressStatus.live => (
        l10n.hostWebAddressLive,
        CatchNoticeTone.success,
      ),
      WebAddressStatus.stopped => (
        l10n.hostWebAddressStopped,
        CatchNoticeTone.danger,
      ),
      WebAddressStatus.paused => (
        l10n.hostWebAddressPaused,
        CatchNoticeTone.danger,
      ),
      WebAddressStatus.failed => (
        l10n.hostWebAddressFailed,
        CatchNoticeTone.danger,
      ),
      WebAddressStatus.ended => (
        l10n.hostWebAddressEnded,
        CatchNoticeTone.neutral,
      ),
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
        final by? => l10n.hostWebAddressAddBy(date: day.format(by)),
        null => null,
      },
      WebAddressStatus.stopped => switch (address.removedAt) {
        final by? => l10n.hostWebAddressFixBy(date: day.format(by)),
        null => null,
      },
      _ => null,
    };
    return CatchNotice.inline(
      key: const ValueKey<String>('web-address-notice'),
      title: title,
      body: [next, ?by].join(' '),
      tone: tone,
    );
  }
}

/// What to add where the address was bought, each part with its own Copy.
class WebAddressRecordsSection extends StatelessWidget {
  const WebAddressRecordsSection({
    super.key,
    required this.address,
    required this.onCopy,
  });

  final OrganizerWebAddress address;
  final ValueChanged<String> onCopy;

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
            container: CatchSectionVariant.menu,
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
              ])
                CatchIndexRow(
                  key: ValueKey<String>(
                    'web-address-${record.type.name}-$part',
                  ),
                  title: label,
                  body: value,
                  onTap: null,
                  end: CatchRowEnd.action(
                    label: l10n.hostWebAddressCopy,
                    semanticLabel: l10n.hostWebAddressCopyPart(part: label),
                    onPressed: () => onCopy(value),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
