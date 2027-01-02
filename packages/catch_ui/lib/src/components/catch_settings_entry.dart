import 'package:flutter/widgets.dart';

/// What may stand in a group of a settings page: a row that opens something, a
/// switch, a count, a choice or a fact, or the notice over the row that failed.
/// Chips, text boxes and buttons are not settings rows; put them behind a
/// [CatchLinkRow].
///
/// [CatchLinkRow]: CatchLinkRow
abstract interface class CatchSettingsEntry implements Widget {}
