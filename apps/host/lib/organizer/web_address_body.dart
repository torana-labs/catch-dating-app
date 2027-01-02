import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What the owner is waiting for on the web address screen.
enum WebAddressTask { add, check, remove }

/// The typed field here whose length the server limits.
enum _WebAddressField { address }

/// Asks for the address the owner bought; once there is one, what to add where
/// it was bought, under the title card that says where it stands
/// ([WebAddressTitleCard]).
class WebAddressBody extends StatelessWidget {
  const WebAddressBody({
    super.key,
    required this.data,
    required this.typed,
    required this.onTyped,
    required this.onRemove,
    required this.onCopy,
    this.task,
    this.error,
    this.uncopied,
  });

  final CatchData<WebAddressStanding> data;

  /// The address being added.
  final String typed;
  final ValueChanged<String> onTyped;
  final ValueChanged<OrganizerWebAddress> onRemove;
  final ValueChanged<String> onCopy;
  final WebAddressTask? task;

  /// Why the last thing the owner tried did not go through.
  final String? error;

  /// The value that was not copied, and why.
  final ({String value, String why})? uncopied;

  static final _limits = <Object, CatchFieldLimits>{
    _WebAddressField.address: CatchContractConstraints
        .requestOrganizerDomainCallablePayloadHostname
        .limits,
  };

  static final _sample = WebAddressStanding(
    available: true,
    canManage: false,
    address: OrganizerWebAddress(
      hostname: CatchSkeleton.sampleRecordTitle,
      registrableDomain: CatchSkeleton.sampleRecordTitle,
      status: WebAddressStatus.waiting,
      generation: 0,
      records: [
        for (final type in [
          WebAddressRecordType.cname,
          WebAddressRecordType.txt,
        ])
          WebAddressRecord(
            type: type,
            name: CatchSkeleton.sampleDateText,
            value: CatchSkeleton.sampleRecordTitle,
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AbsorbPointer(
      absorbing: task != null,
      child: CatchFormScope(
        limits: _limits,
        child: CatchDataBody<WebAddressStanding>(
          data: data,
          sample: _sample,
          sectionsBuilder: (standing) => switch (standing.address) {
            null => [
              CatchTextField(
                key: const ValueKey<String>('web-address-field'),
                field: _WebAddressField.address,
                label: l10n.hostWebAddressField,
                example: l10n.hostWebAddressFieldExample,
                help: l10n.hostWebAddressFieldHelp,
                mode: CatchTextFieldMode.web,
                value: typed,
                error: error,
                onChanged: onTyped,
              ),
            ],
            final address => [
              if (error case final error?)
                CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
              if (address.status != WebAddressStatus.paused) ...[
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
                  WebAddressRecordSection(
                    key: ValueKey<String>(
                      'web-address-record-${record.type.name}',
                    ),
                    record: record,
                    domain: address.registrableDomain,
                    onCopy: onCopy,
                    uncopied: uncopied,
                  ),
                if (standing.canManage &&
                    address.status != WebAddressStatus.ended)
                  CatchSection(
                    children: [
                      CatchLinkRow(
                        key: const ValueKey<String>('web-address-remove'),
                        title: l10n.hostWebAddressRemove,
                        destructive: true,
                        busy: task == WebAddressTask.remove,
                        onTap: () => onRemove(address),
                      ),
                    ],
                  ),
              ],
            ],
          },
        ),
      ),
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
            onPressed: onCheck,
          ),
      ],
    );
  }
}

/// One thing to add where the address was bought, each part with its own Copy.
class WebAddressRecordSection extends StatelessWidget {
  const WebAddressRecordSection({
    super.key,
    required this.record,
    required this.domain,
    required this.onCopy,
    this.uncopied,
  });

  final WebAddressRecord record;

  /// The address the record goes under.
  final String domain;
  final ValueChanged<String> onCopy;
  final ({String value, String why})? uncopied;

  /// The name as most providers ask for it: without the address it is under.
  String get _shortName => record.name.endsWith('.$domain')
      ? record.name.substring(0, record.name.length - domain.length - 1)
      : record.name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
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
            ('name', l10n.hostWebAddressName, _shortName),
            ('value', l10n.hostWebAddressValue, record.value),
          ],
        ]) ...[
          if (uncopied case final failed? when failed.value == value)
            CatchNotice.inline(tone: CatchNoticeTone.danger, body: failed.why),
          CatchFactRow(
            key: ValueKey<String>('web-address-${record.type.name}-$part'),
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
