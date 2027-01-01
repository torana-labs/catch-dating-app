import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_host_app/events/roster/host_roster_import_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class HostRosterMappingField extends StatelessWidget {
  const HostRosterMappingField({
    super.key,
    required this.field,
    required this.headers,
    required this.columnHints,
    required this.value,
    required this.onChanged,
  });

  final HostRosterField field;
  final List<String> headers;

  /// What each column of [headers] holds: the file is read on the server, so
  /// there are no values to show.
  final List<String> columnHints;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = value;
    return CatchMenu<int>.anchored(
      items: [
        for (var option = -1; option < headers.length; option++)
          CatchMenuItem<int>(
            value: option,
            label: option == -1
                ? context.l10n.hostsOperationalRosterDoNotImport
                : headers[option],
            selected: option == (selected ?? -1),
            variant: CatchMenuItemVariant.choice,
          ),
      ],
      onSelected: (option, _) => onChanged(option == -1 ? null : option),
      builder: (context, controller, _) => CatchLinkRow(
        title: hostRosterFieldCopy(context, field),
        support: selected == null
            ? null
            : columnHints.elementAtOrNull(selected),
        value: selected == null
            ? context.l10n.hostsOperationalRosterDoNotImport
            : headers[selected],
        onTap: controller.isOpen ? controller.close : controller.open,
      ),
    );
  }
}
