import 'dart:async';

import 'package:catch_host_app/programs/planner/inbox/program_inbox_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Saves [label] and [variants], or archives the reply. The same change tried
/// again carries the same `attempt`, so a save whose answer was lost is not
/// made twice.
typedef HostProgramSavedReplySave =
    Future<void> Function({
      required String label,
      required List<ProgramCannedReplyVariant> variants,
      required bool archived,
      required int attempt,
    });

/// Writing or changing one saved reply: its name and its text in each
/// language. It stays open until [onSave] succeeds, so nothing typed is lost
/// to a failed save.
class HostProgramSavedReplySheet extends StatefulWidget {
  const HostProgramSavedReplySheet({
    super.key,
    required this.isNew,
    required this.onSave,
    this.label = '',
    this.variants = const [],
  });

  final bool isNew;
  final String label;
  final List<ProgramCannedReplyVariant> variants;
  final HostProgramSavedReplySave onSave;

  @override
  State<HostProgramSavedReplySheet> createState() =>
      _HostProgramSavedReplySheetState();
}

enum _ReplyField { name, text }

/// A language whose text is left empty isn't saved.
final _replyLimits = <Object, CatchFieldLimits>{
  _ReplyField.name: CatchContractConstraints
      .upsertProgramWhatsappCannedReplyCallablePayloadLabel
      .limits,
  _ReplyField.text: CatchContractConstraints
      .upsertProgramWhatsappCannedReplyCallablePayloadVariantsItemsText
      .limits
      .whenGiven,
};

class _HostProgramSavedReplySheetState
    extends State<HostProgramSavedReplySheet> {
  late String _label = widget.label;
  late final Map<ProgramAssistantLanguage, String> _texts = {
    if (widget.variants.isEmpty) ProgramAssistantLanguage.en: '',
    for (final variant in widget.variants) variant.language: variant.text,
  };
  var _attempt = 0;
  var _saving = false;
  var _deleting = false;
  Object? _error;

  bool get _ready =>
      _label.trim().isNotEmpty &&
      _texts.values.any((text) => text.trim().isNotEmpty);

  void _edit(VoidCallback change) => setState(() {
    change();
    _attempt++;
  });

  Future<void> _save({bool archived = false}) async {
    setState(() {
      _saving = !archived;
      _deleting = archived;
      _error = null;
    });
    try {
      // Deleting keeps what was saved; only a save takes the new words.
      await widget.onSave(
        label: archived ? widget.label : _label.trim(),
        variants: archived
            ? widget.variants
            : [
                for (final MapEntry(key: language, value: text)
                    in _texts.entries)
                  if (text.trim().isNotEmpty)
                    ProgramCannedReplyVariant(
                      language: language,
                      text: text.trim(),
                    ),
              ],
        archived: archived,
        attempt: _attempt,
      );
      if (mounted) Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _deleting = false;
        _error = error;
      });
    }
  }

  void _delete() {
    // Never the attempt a save already used: the two are different changes.
    _attempt++;
    unawaited(_save(archived: true));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final missing = [
      for (final language in ProgramAssistantLanguage.values)
        if (!_texts.containsKey(language)) language,
    ];
    return CatchFormScope(
      limits: _replyLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-programme-saved-reply-name'),
                field: _ReplyField.name,
                label: l10n.hostProgramSavedReplyName,
                help: l10n.hostProgramSavedReplyNameHelp,
                value: _label,
                onChanged: (value) => _edit(() => _label = value),
              ),
              for (final MapEntry(key: language, value: text) in _texts.entries)
                CatchTextField.paragraph(
                  key: ValueKey<String>(
                    'host-programme-saved-reply-text-${language.name}',
                  ),
                  field: _ReplyField.text,
                  label: l10n.hostProgramSavedReplyText(
                    language: hostProgramInboxLanguageName(l10n, language),
                  ),
                  value: text,
                  onChanged: (value) => _edit(() => _texts[language] = value),
                ),
            ],
          ),
          if (missing.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramSavedReplyAddLanguage,
              dividers: CatchSectionPlacement.none,
              footer: CatchText(
                l10n.hostProgramSavedReplyLanguageNote,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
              ),
              children: [
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g6,
                  wrap: true,
                  children: [
                    for (final language in missing)
                      CatchChip.filter(
                        key: ValueKey<String>(
                          'host-programme-saved-reply-add-${language.name}',
                        ),
                        label: hostProgramInboxLanguageName(l10n, language),
                        size: CatchChipSize.sm,
                        onPressed: () => _edit(() => _texts[language] = ''),
                      ),
                  ],
                ),
              ],
            ),
        ],
        key: const ValueKey<String>('host-programme-saved-reply-sheet'),
        title: widget.isNew
            ? l10n.hostProgramSavedReplyNew
            : l10n.hostProgramSavedReplyEdit,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-programme-saved-reply-save'),
          label: l10n.programsWorkspaceFunctionSave,
          loading: _saving,
          onPressed: _ready ? () => unawaited(_save()) : null,
        ),
        secondary: widget.isNew
            ? null
            : CatchDockAction(
                key: const ValueKey<String>(
                  'host-programme-saved-reply-delete',
                ),
                label: l10n.hostProgramSavedReplyDelete,
                destructive: true,
                loading: _deleting,
                onPressed: _delete,
              ),
        error: switch (_error) {
          final error? => appErrorMessage(error, l10n: l10n),
          null => null,
        },
      ),
    );
  }
}
