/// Copy waiting for `app_en.arb`, named as its keys will be. The same words
/// are in `build/new_strings_photos_venues.json`.
abstract final class PendingCreateCopy {
  static const hostCreatePhotoMakeCover = 'Make cover';
  static const hostCreatePhotoRemove = 'Remove';
  static String hostCreatePhotosNotAdded({required int count}) =>
      count == 1 ? "1 photo wasn't added." : "$count photos weren't added.";
  static const hostCreatePhotoChangeNotSaved =
      "Your photo change wasn't saved.";
  static const hostCreateSavedPlaces = 'Saved places';
  static const hostCreateSavePlace = 'Save this place for next time';
  static const hostCreatePlaceSaved = 'Saved';
  static const hostCreateSavedPlaceRemove = 'Remove';
  static String hostCreateSavedPlaceRemoveNamed({required String place}) =>
      'Remove $place from saved places';
}
