import 'dart:async';

import 'package:catch_host_app/programs/planner/inbox/program_inbox_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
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

class _HostProgramSavedReplySheetState
    extends State<HostProgramSavedReplySheet> {
  late String _label = widget.label;
  late final Map<ProgramAssistantLanguage, String> _texts = {
    if (widget.variants.isEmpty) ProgramAssistantLanguage.en: '',
    for (final variant in widget.variants) variant.language: variant.text,
  };
  var _attempt = 0;
  var _busy = false;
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
      _busy = true;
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
        _busy = false;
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
    final copy = catchFieldCopy(l10n);
    final missing = [
      for (final language in ProgramAssistantLanguage.values)
        if (!_texts.containsKey(language)) language,
    ];
    return CatchSheet.standard(
      key: const ValueKey<String>('host-programme-saved-reply-sheet'),
      title: widget.isNew
          ? l10n.hostProgramSavedReplyNew
          : l10n.hostProgramSavedReplyEdit,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-programme-saved-reply-save'),
        label: l10n.programsWorkspaceFunctionSave,
        role: CatchButtonEmphasis.commit,
        onPressed: _ready && !_busy ? () => unawaited(_save()) : null,
      ),
      child: CatchStack(
        gap: CatchStackGap.g24,
        children: [
          if (_error case final error?) CatchLocalizedErrorBanner(error),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchField.input(
                key: const ValueKey<String>('host-programme-saved-reply-name'),
                copy: copy,
                title: l10n.hostProgramSavedReplyName,
                helperText: l10n.hostProgramSavedReplyNameHelp,
                initialValue: _label,
                contractExemption:
                    'The label of upsertProgramWhatsappCannedReply.',
                maxLength: 40,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (value) => _edit(() => _label = value),
              ),
              for (final language in _texts.keys)
                CatchField.input(
                  key: ValueKey<String>(
                    'host-programme-saved-reply-text-${language.name}',
                  ),
                  copy: copy,
                  title: l10n.hostProgramSavedReplyText(
                    language: hostProgramInboxLanguageName(l10n, language),
                  ),
                  initialValue: _texts[language],
                  contractExemption:
                      'One text of variants in '
                      'upsertProgramWhatsappCannedReply.',
                  maxLength: 1024,
                  minLines: 3,
                  maxLines: 8,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (value) => _edit(() => _texts[language] = value),
                ),
            ],
          ),
          if (missing.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramSavedReplyAddLanguage,
              note: l10n.hostProgramSavedReplyLanguageNote,
              dividers: CatchSectionPlacement.none,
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
          if (!widget.isNew)
            CatchButton(
              key: const ValueKey<String>('host-programme-saved-reply-delete'),
              label: l10n.hostProgramSavedReplyDelete,
              variant: CatchButtonVariant.danger,
              fullWidth: true,
              onPressed: _busy ? null : _delete,
            ),
        ],
      ),
    );
  }
}
