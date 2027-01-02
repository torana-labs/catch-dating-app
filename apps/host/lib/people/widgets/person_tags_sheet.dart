import 'dart:async';

import 'package:catch_host_app/people/people_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A person's tags, all on: the host turns off the ones to take away. It stays
/// open while [onSave] runs and closes once that worked.
class HostPersonTagsSheet extends StatefulWidget {
  const HostPersonTagsSheet({
    super.key,
    required this.tags,
    required this.onSave,
  });

  final List<String> tags;

  /// Saves the tags that stay; what it throws shows over the button.
  final Future<void> Function(Set<String> tags) onSave;

  @override
  State<HostPersonTagsSheet> createState() => _HostPersonTagsSheetState();
}

class _HostPersonTagsSheetState extends State<HostPersonTagsSheet>
    with HostPeopleSheetSaving {
  late Set<String> _kept = widget.tags.toSet();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchMultiChoiceField<String>(
          label: l10n.hostPeopleFilterTags,
          help: l10n.hostPeopleEditTagsHelp,
          options: [
            for (final tag in widget.tags)
              CatchSelectionMenuItem(value: tag, label: tag),
          ],
          values: _kept,
          optional: true,
          onChanged: (kept) => setState(() => _kept = kept),
        ),
      ],
      title: l10n.hostPeopleEditTags,
      error: saveError,
      primary: CatchDockAction(
        label: l10n.hostPeopleEditTagsSave,
        loading: saving,
        onPressed: _kept.length == widget.tags.toSet().length
            ? null
            : () => unawaited(save(() => widget.onSave(_kept))),
      ),
    );
  }
}
