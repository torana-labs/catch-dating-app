import 'dart:async';

import 'package:catch_host_app/people/people_sheet_saving.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A person's tags, all on, to turn off the ones to take away, and a field for
/// one to add. The keyboard's done key puts that one among the others, so
/// several can be added before they are saved together. It stays open while
/// [onSave] runs and closes once that worked.
class HostPersonTagsSheet extends StatefulWidget {
  const HostPersonTagsSheet({
    super.key,
    required this.tags,
    required this.onSave,
  });

  final List<String> tags;

  /// Saves all the tags the person has from now on; what it throws shows over
  /// the button.
  final Future<void> Function(Set<String> tags) onSave;

  @override
  State<HostPersonTagsSheet> createState() => _HostPersonTagsSheetState();
}

class _HostPersonTagsSheetState extends State<HostPersonTagsSheet>
    with HostPeopleSheetSaving {
  /// The tags to pick from: the person's, and the ones added here.
  late final Set<String> _tags = widget.tags.toSet();
  late Set<String> _kept = {..._tags};
  String _typed = '';

  void _add() => setState(() {
    final tag = _typed.trim();
    if (tag.isEmpty || _kept.length >= HostPeopleCommands.tagLimit) return;
    _tags.add(tag);
    _kept = {..._kept, tag};
    _typed = '';
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const most = HostPeopleCommands.tagLimit;
    final limit = l10n.hostPeopleTagLimit(count: most);
    final typed = _typed.trim();
    final next = {..._kept, if (typed.isNotEmpty) typed};
    final first = widget.tags.isEmpty;
    return CatchFormScope(
      limits: {
        HostPersonTagsSheet: CatchFieldLimits(
          maxLength: CatchContractConstraints
              .mutateOrganizerContactCallablePayloadManualTagsItems
              .maxLength,
        ),
      },
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              if (_tags.isNotEmpty)
                CatchMultiChoiceField<String>(
                  label: l10n.hostPeopleFilterTags,
                  help: l10n.hostPeopleEditTagsHelp,
                  options: [
                    for (final tag in _tags)
                      CatchSelectionMenuItem(value: tag, label: tag),
                  ],
                  values: _kept,
                  optional: true,
                  onChanged: (kept) => setState(() => _kept = kept),
                ),
              CatchTextField(
                // No contract: the scope above passes the length on.
                field: HostPersonTagsSheet,
                label: first ? l10n.hostPeopleTagField : l10n.hostPeopleAddTag,
                help: limit,
                error: next.length > most ? limit : null,
                value: _typed,
                autofocus: first,
                onChanged: (text) => setState(() => _typed = text),
                onDone: (_) => _add(),
              ),
            ],
          ),
        ],
        title: first ? l10n.hostPeopleAddTag : l10n.hostPeopleEditTags,
        error: saveError,
        primary: CatchDockAction(
          label: first
              ? l10n.hostPeopleAddTagSave
              : l10n.hostPeopleEditTagsSave,
          loading: saving,
          onPressed: next.length > most || setEquals(next, widget.tags.toSet())
              ? null
              : () => unawaited(save(() => widget.onSave(next))),
        ),
      ),
    );
  }
}
