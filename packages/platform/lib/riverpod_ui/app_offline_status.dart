import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';

/// What every page says while the phone is offline: a line in its top bar, and
/// the cause on a page that didn't load.
CatchBannerStatus appOfflineStatus(AppLocalizations l10n) => CatchBannerStatus(
  id: 'connectivity.offline',
  label: l10n.sharedOfflineTitle,
  message: l10n.sharedOfflineBody,
  failure: l10n.coreAppErrorMessageVisiblecopyWeAreHavingTrouble,
  icon: CatchIcons.offline,
);
