import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

typedef InlineSaveCallback = VoidCallback;

/// Saves the profile fields an inline editor changed. The connected profile
/// edit body builds it from the profile edit controller, so the editors take
/// it as a value and never reach a provider.
@immutable
class ProfileFieldSaver {
  const ProfileFieldSaver({
    required this.saveFields,
    required this.saveFieldsFromLatest,
  });

  /// Saves [UpdateUserProfilePatch] as given.
  final Future<void> Function(UpdateUserProfilePatch patch) saveFields;

  /// Reads the latest saved profile, then saves the patch built from it.
  final Future<void> Function(
    UpdateUserProfilePatch Function(UserProfile latest) buildPatch,
  )
  saveFieldsFromLatest;
}

mixin InlineSaveState<T extends StatefulWidget> on State<T> {
  bool _isSaving = false;
  Object? _saveError;

  bool get isSaving => _isSaving;
  Object? get saveError => _saveError;

  void clearSaveError() {
    if (_saveError == null) return;
    setState(() => _saveError = null);
  }

  /// Runs [save] through the editor's field-local pending and error state.
  Future<bool> saveWith(Future<void> Function() save) async {
    if (_isSaving) return false;
    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      await save();
      if (!mounted) return false;
      setState(() => _isSaving = false);
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() {
        _isSaving = false;
        _saveError = error;
      });
      return false;
    }
  }

  Widget? buildSaveError() {
    final error = _saveError;
    if (error == null) return null;
    return CatchNotice.inline(
      tone: CatchNoticeTone.danger,
      body: appErrorMessage(
        error,
        l10n: context.l10n,
        context: AppErrorContext.profile,
      ),
    );
  }
}
