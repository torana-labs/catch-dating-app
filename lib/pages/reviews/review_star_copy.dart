import 'package:catch_l10n/l10n.dart';

/// The accessible name of one star choice in a review rating input, such as
/// "Rate 4 stars". Pass it to `CatchRating.input` as `optionLabelBuilder`.
String reviewStarOptionLabel(AppLocalizations l10n, int stars) =>
    l10n.reviewsStarRatingLabelRateValueStarValue2(
      value: stars,
      value2: stars == 1 ? '' : l10n.reviewsStarRatingLabelS,
    );

/// The hover and long-press hint of one star choice, such as "4 stars".
/// Pass it to `CatchRating.input` as `optionHintBuilder`.
String reviewStarOptionHint(AppLocalizations l10n, int stars) =>
    l10n.reviewsStarRatingMessageValueStarValue2(
      value: stars,
      value2: stars == 1 ? '' : l10n.reviewsStarRatingMessageS,
    );
