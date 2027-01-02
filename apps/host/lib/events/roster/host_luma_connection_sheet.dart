import 'package:catch_audience/data/host_provider_repository.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class HostLumaConnectionInput {
  const HostLumaConnectionInput({
    required this.externalEventId,
    required this.apiKey,
  });

  final String externalEventId;
  final String apiKey;
}

enum _LumaField { apiKey }

final _limits = {
  _LumaField.apiKey: CatchContractConstraints
      .listOrganizerLumaEventsCallablePayloadApiKey
      .limits,
};

class HostLumaConnectionSheet extends StatefulWidget {
  const HostLumaConnectionSheet({
    super.key,
    required this.organizerId,
    required this.eventId,
    required this.controller,
  });

  final String organizerId;
  final String eventId;
  final HostOperationalRosterController controller;

  @override
  State<HostLumaConnectionSheet> createState() =>
      _HostLumaConnectionSheetState();
}

class _HostLumaConnectionSheetState extends State<HostLumaConnectionSheet> {
  var _typed = '';
  var _showErrors = false;
  var _loading = false;
  Object? _error;

  @override
  Widget build(BuildContext context) {
    final apiKey = _typed.trim();
    final error = _error;
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        [
          CatchTextField(
            field: _LumaField.apiKey,
            label: context.l10n.hostsOperationalRosterProviderApiKey,
            mode: CatchTextFieldMode.secret,
            help: context.l10n.hostsOperationalRosterProviderApiKeyHelp,
            error: _showErrors && apiKey.length < 16
                ? context.l10n.hostsOperationalRosterProviderFieldRequired
                : null,
            value: _typed,
            onChanged: (key) => setState(() => _typed = key),
          ),
        ],
        title: context.l10n.hostsOperationalRosterProviderConnectTitle,
        subtitle: context.l10n.hostsOperationalRosterProviderConnectBody,
        primary: CatchDockAction(
          label: context.l10n.hostsOperationalRosterProviderChooseEvent,
          onPressed: _verifyAndChoose,
          loading: _loading,
        ),
        error: error == null
            ? null
            : appErrorMessage(
                error,
                l10n: context.l10n,
                context: AppErrorContext.event,
              ),
      ),
    );
  }

  Future<void> _verifyAndChoose() async {
    if (_loading) return;
    final apiKey = _typed.trim();
    if (apiKey.length < 16) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final choices = await widget.controller.listLumaEvents(
        organizerId: widget.organizerId,
        eventId: widget.eventId,
        apiKey: apiKey,
      );
      if (!mounted) return;
      final choice = await showCatchBottomSheet<HostProviderEventChoice>(
        context: context,
        builder: (context) => HostLumaEventChoiceSheet(choices: choices),
      );
      if (choice != null && mounted) {
        Navigator.of(context).pop(
          HostLumaConnectionInput(
            externalEventId: choice.externalEventId,
            apiKey: apiKey,
          ),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}

class HostLumaEventChoiceSheet extends StatelessWidget {
  const HostLumaEventChoiceSheet({super.key, required this.choices});

  final HostProviderEventChoices choices;

  @override
  Widget build(BuildContext context) {
    return CatchSheet.sections(
      [
        if (choices.events.isEmpty)
          CatchSection(
            empty: context.l10n.hostsOperationalRosterProviderNoEventsBody,
            children: const [],
          )
        else ...[
          if (choices.truncated)
            CatchNotice.inline(
              tone: CatchNoticeTone.neutral,
              body: context.l10n.hostsOperationalRosterProviderEventsTruncated,
            ),
          CatchSection(
            children: [
              for (final event in choices.events)
                CatchEventRow(
                  title: event.name,
                  date: CatchIndexRowDate(
                    day: AppTimeFormatters.shortWeekday(
                      event.startAt.toLocal(),
                    ),
                    date: '${event.startAt.toLocal().day}',
                  ),
                  support: AppTimeFormatters.dateTime(event.startAt.toLocal()),
                  onTap: () => Navigator.of(context).pop(event),
                ),
            ],
          ),
        ],
      ],
      title: context.l10n.hostsOperationalRosterProviderChooseEventTitle,
      subtitle: context.l10n.hostsOperationalRosterProviderChooseEventBody(
        calendar: choices.calendarName,
      ),
    );
  }
}
