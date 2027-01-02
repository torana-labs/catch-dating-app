import 'package:catch_ui/catch_ui.dart';

String _clear(String label) => 'Effacer $label';
String _count(int count) => 'Filtrer, $count';

/// The kit's words in another language, which tells them from the English a
/// piece says outside every scope.
final frenchWords = CatchCopy(
  field: CatchCopy.english.field,
  search: const CatchSearchFieldCopy(
    searchLabel: 'Rechercher',
    clearTooltip: _clear,
    filterLabel: 'Filtrer',
    filterCountLabel: _count,
  ),
  datePicker: const CatchPickerCopy(
    title: 'Choisir une date',
    cancelLabel: 'Annuler',
    doneLabel: 'Terminé',
  ),
  timePicker: const CatchPickerCopy(
    title: 'Choisir une heure',
    cancelLabel: 'Annuler',
    doneLabel: 'Terminé',
  ),
  cancel: 'Annuler',
  confirm: 'Confirmer',
  stepDone: 'Fait',
  stepNow: 'Maintenant',
  stepNext: 'Ensuite',
  fewer: CatchCopy.english.fewer,
  more: CatchCopy.english.more,
  noMatches: CatchCopy.english.noMatches,
  date: CatchCopy.english.date,
  duration: CatchCopy.english.duration,
  noName: 'Sans nom',
  chooseOne: 'Choisir',
  chooseDate: 'Choisir une date',
  chooseTime: 'Choisir une heure',
  chooseSeveral: 'Choisir',
  keepOne: CatchCopy.english.keepOne,
  pickUpTo: CatchCopy.english.pickUpTo,
  outsideLimits: CatchCopy.english.outsideLimits,
);
