import 'package:catch_host_app/live/assistance/event_assistance_late_join_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _LimitField { attempts, perChannel, gap }

/// When messages stop and how often each is tried: a list to read, and fields
/// once [onCustomize] asked for them. The live and the practice form share it.
class EventAssistanceRuntimeLimitsSection extends StatelessWidget {
  const EventAssistanceRuntimeLimitsSection({
    super.key,
    required this.responseDeadline,
    required this.deliveryPolicy,
    required this.customizing,
    required this.onCustomize,
    required this.onDeliveryChanged,
    required this.onDeadline,
    required this.onClearDeadline,
    this.expiresAt,
    this.onExpiry,
    this.onUseEventEnd,
    this.note,
  });

  /// When messages stop. Without [onExpiry] nobody can change that.
  final int? expiresAt;
  final int? responseDeadline;
  final AssistanceDeliveryPolicy deliveryPolicy;
  final bool customizing;

  /// Turns the list into fields and back; null when nothing can be changed.
  final VoidCallback? onCustomize;
  final ValueChanged<AssistanceDeliveryPolicy> onDeliveryChanged;
  final VoidCallback onDeadline, onClearDeadline;
  final VoidCallback? onExpiry;

  /// Null while messages already stop with the event.
  final VoidCallback? onUseEventEnd;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final policy = deliveryPolicy;
    final until = expiresAt == null ? null : lateJoinTimeLabel(expiresAt!);
    final deadline = responseDeadline == null
        ? null
        : lateJoinTimeLabel(responseDeadline!);
    void change({int? total, int? perRoute, int? gap}) => onDeliveryChanged(
      AssistanceDeliveryPolicy(
        maxAttempts: total ?? policy.maxAttempts,
        maxAttemptsPerRoute: perRoute ?? policy.maxAttemptsPerRoute,
        minimumRetrySeconds: gap ?? policy.minimumRetrySeconds,
      ),
    );
    final note = [
      if (customizing) ...[
        l.eventAssistanceRuntimeAttemptsBody,
        l.eventAssistanceRuntimeGapBody,
      ],
      ?this.note,
    ].join(' ');
    return CatchFormScope(
      limits: {
        _LimitField.attempts: CatchContractConstraints
            .setEventAssistanceRuntimeConfigCallablePayloadCommandConfigurationOptionsDeliveryPolicyMaxAttempts
            .limits,
        _LimitField.perChannel: CatchContractConstraints
            .setEventAssistanceRuntimeConfigCallablePayloadCommandConfigurationOptionsDeliveryPolicyMaxAttemptsPerRoute
            .limits,
        _LimitField.gap: CatchContractConstraints
            .setEventAssistanceRuntimeConfigCallablePayloadCommandConfigurationOptionsDeliveryPolicyMinimumRetrySeconds
            .limits,
      },
      child: CatchSection(
        title: l.eventAssistanceSettingsLimits,
        action: onCustomize == null
            ? null
            : CatchSectionAction(
                label: customizing
                    ? l.eventAssistanceSettingsHide
                    : l.eventAssistanceSettingsChange,
                onPressed: onCustomize,
              ),
        footer: note.isEmpty
            ? null
            : CatchText(
                note,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
        children: [
          if (!customizing) ...[
            if (until != null)
              CatchFactRow(label: l.eventAssistanceRuntimeUntil, value: until),
            CatchFactRow(
              label: l.eventAssistanceRuntimeDeadline,
              value: deadline ?? l.eventAssistanceRuntimeNoDeadline,
            ),
            CatchFactRow(
              label: l.eventAssistanceRuntimeAttempts,
              value: '${policy.maxAttempts}',
            ),
            CatchFactRow(
              label: l.eventAssistanceRuntimePerChannel,
              value: '${policy.maxAttemptsPerRoute}',
            ),
            CatchFactRow(
              label: l.eventAssistanceRuntimeGap,
              value: '${policy.minimumRetrySeconds}',
            ),
          ] else ...[
            if (onExpiry != null)
              CatchPickerField(
                key: const ValueKey('runtime.until'),
                label: l.eventAssistanceRuntimeUntil,
                placeholder: l.eventAssistanceRuntimeUseEventEnd,
                text: onUseEventEnd == null ? null : until,
                icon: CatchIcons.time,
                onOpen: onExpiry,
                onClear: onUseEventEnd,
              ),
            CatchPickerField(
              key: const ValueKey('runtime.deadline'),
              label: l.eventAssistanceRuntimeDeadline,
              help: l.eventAssistanceRuntimeDeadlineBody,
              placeholder: l.eventAssistanceRuntimeNoDeadline,
              text: deadline,
              icon: CatchIcons.time,
              onOpen: onDeadline,
              onClear: onClearDeadline,
            ),
            CatchStepperField(
              key: const ValueKey('runtime.attempts'),
              title: l.eventAssistanceRuntimeAttempts,
              field: _LimitField.attempts,
              value: policy.maxAttempts,
              onChanged: (v) => change(total: v),
            ),
            CatchStepperField(
              key: const ValueKey('runtime.perChannel'),
              title: l.eventAssistanceRuntimePerChannel,
              field: _LimitField.perChannel,
              value: policy.maxAttemptsPerRoute,
              onChanged: (v) => change(perRoute: v),
            ),
            CatchStepperField(
              key: const ValueKey('runtime.retryGap'),
              title: l.eventAssistanceRuntimeGap,
              field: _LimitField.gap,
              value: policy.minimumRetrySeconds,
              onChanged: (v) => change(gap: v),
            ),
          ],
        ],
      ),
    );
  }
}

Future<int?> chooseRuntimeTime(
  BuildContext context, {
  required int serverTime,
  required int eventEnd,
  required int initial,
}) async {
  if (eventEnd <= serverTime) return null;
  final first = DateTime.fromMillisecondsSinceEpoch(serverTime);
  final last = DateTime.fromMillisecondsSinceEpoch(eventEnd);
  var chosen = DateTime.fromMillisecondsSinceEpoch(
    initial.clamp(serverTime, eventEnd),
  );
  if (!DateUtils.isSameDay(first, last)) {
    final date = await showCatchDatePicker(
      context: context,
      initialDate: chosen,
      firstDate: first,
      lastDate: last,
    );
    if (!context.mounted || date == null) return null;
    chosen = DateTime(
      date.year,
      date.month,
      date.day,
      chosen.hour,
      chosen.minute,
    );
  }
  final time = await showCatchTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(chosen),
  );
  if (!context.mounted || time == null) return null;
  return DateTime(
    chosen.year,
    chosen.month,
    chosen.day,
    time.hour,
    time.minute,
  ).millisecondsSinceEpoch;
}
