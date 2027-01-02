import 'package:catch_consumer_app/profile/self_profile_edit_tab_state.dart';
import 'package:catch_profiles/domain/profile_photo.dart';

class SelfProfilePhotoIntentFactory {
  const SelfProfilePhotoIntentFactory();

  SelfProfilePhotoEditorRequest editorRequest({
    required SelfProfilePhotoGridState state,
    required int index,
  }) {
    return SelfProfilePhotoEditorRequest(
      index: index,
      photo: index < state.profilePhotos.length
          ? state.profilePhotos[index]
          : null,
      canDelete: state.canDeletePhotos,
    );
  }

  SelfProfilePhotoReorderIntent reorderIntent({
    required int fromIndex,
    required int toIndex,
  }) {
    return SelfProfilePhotoReorderIntent(
      fromIndex: fromIndex,
      toIndex: toIndex,
    );
  }
}

class SelfProfilePhotoEditorRequest {
  const SelfProfilePhotoEditorRequest({
    required this.index,
    required this.photo,
    required this.canDelete,
  });

  final int index;
  final ProfilePhoto? photo;
  final bool canDelete;
}

class SelfProfilePhotoReorderIntent {
  const SelfProfilePhotoReorderIntent({
    required this.fromIndex,
    required this.toIndex,
  });

  final int fromIndex;
  final int toIndex;
}
