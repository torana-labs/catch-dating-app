/// Explore feature — public API barrel.
///
/// Prefer importing this barrel over individual files so internal reorg stays
/// invisible to external consumers.
///
library;

export 'presentation/explore_feed_providers.dart'; // public-api: provider seam for route composition
export 'presentation/explore_feed_view_model.dart'; // public-api: read-model seam for route composition
export 'presentation/explore_map_screen.dart'; // public-api: route entry point exposed to app routing
export 'presentation/explore_organizer_display_state.dart'; // public-api: presentation value/helper API used across feature boundaries
export 'presentation/explore_screen.dart'; // public-api: route entry point exposed to app routing
export 'presentation/explore_state.dart'; // public-api: presentation value/helper API used across feature boundaries
export 'presentation/explore_view_model.dart'; // public-api: read-model seam for route composition
export 'presentation/widgets/explore_city_picker.dart'; // public-api: shared presentation component used outside this feature
