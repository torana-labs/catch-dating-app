/// User Profile feature — public API barrel.
///
/// Prefer importing this barrel over individual files so internal reorg stays
/// invisible to the ~20 external consumers across 10 features.
///
library;

/// ## Data
export 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';

/// ## Domain
export 'package:catch_dating_app/contexts/profiles/domain/profile_photo.dart';
export 'package:catch_dating_app/contexts/profiles/domain/profile_photo_policy.dart';
export 'package:catch_dating_app/contexts/profiles/domain/profile_prompts.dart';
export 'package:catch_dating_app/contexts/profiles/domain/profile_readiness.dart';
export 'package:catch_dating_app/contexts/profiles/domain/profile_validation.dart';
export 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
