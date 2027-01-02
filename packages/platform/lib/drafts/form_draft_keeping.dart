import 'dart:convert';

import 'package:catch_platform/drafts/form_draft_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps what is typed into a form on this device until it is sent or saved,
/// and puts it back when the form opens again.
///
/// Call [watchDraft] in build with the form's name, [keepDraft] after each
/// change and [dropDraft] once it is sent, saved or thrown away.
mixin FormDraftKeeping<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  String? _form;
  FormDraftController? _controller;

  /// The form's own values as they are now; null when nothing here is worth
  /// keeping.
  Map<String, Object?>? get draftValues;

  /// Puts [values] from last time into the form. A value this build does not
  /// know how to read is left out.
  void restoreDraft(Map<String, Object?> values);

  /// Follows the draft of [form]; null while the form does not know what it
  /// is about yet. What was kept never replaces what is already typed.
  void watchDraft(String? form) {
    if (form == null) return;
    final draft = formDraftControllerProvider(form);
    ref.listen(draft, (_, kept) {
      if (kept.isLoading || _form == form) return;
      _form = form;
      final values = kept.value;
      if (values != null && draftValues == null) restoreDraft(values);
    });
    _controller = ref.read(draft.notifier);
  }

  /// The form is about to show another thing: what changes until the next
  /// [watchDraft] is not this draft's.
  void leaveDraft() {
    _controller = null;
    _form = null;
  }

  void keepDraft() => _controller?.keep(draftValues);

  /// Takes [sent] out of the draft once the form has closed; see
  /// [FormDraftController.forget].
  Future<void> forgetDraft(Map<String, Object?> sent) async =>
      _controller?.forget(sent);

  /// A send can outlive the form, so take this before waiting for it.
  Future<void> Function() get dropDraft {
    final controller = _controller;
    return () async => controller?.drop();
  }
}

/// What [now] has that [saved] does not, for a form that edits something
/// already saved: only what was changed is kept, so the rest still follows
/// what is saved by then. Null when nothing was changed.
Map<String, Object?>? draftChanges(
  Map<String, Object?> saved,
  Map<String, Object?> now,
) {
  final changes = {
    for (final MapEntry(:key, :value) in now.entries)
      if (jsonEncode(value) != jsonEncode(saved[key])) key: value,
  };
  return changes.isEmpty ? null : changes;
}
