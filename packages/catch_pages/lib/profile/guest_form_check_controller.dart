import 'package:catch_platform/cache/cache_policies.dart';
import 'package:catch_profiles/data/form_profile_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'guest_form_check_controller.g.dart';

@riverpod
GuestFormCheck guestFormCheck(Ref ref) =>
    GuestFormCheck(ref.watch(formProfileRepositoryProvider));

/// Whether a guest came through an organizer's form.
class GuestFormCheck {
  const GuestFormCheck(this._forms);

  final FormProfileRepository _forms;

  /// False too where their forms can't be read.
  Future<bool> hasForm(String? uid) async {
    if (uid == null) return false;
    try {
      final forms = await _forms
          .list(uid)
          .timeout(CachePolicies.defaultFirstLoad);
      return forms.items.isNotEmpty;
    } on Object {
      return false;
    }
  }
}
