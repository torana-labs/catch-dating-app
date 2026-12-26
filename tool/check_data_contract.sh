#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/.." && pwd)"
cd "$repo_root"

echo "==> Checking generated shared business constants"
node tool/contracts/generate_business_rules.mjs --check

echo "==> Checking schema contract sources"
node tool/contracts/validate_schema_contracts.mjs

echo "==> Checking the market catalog and its generated copies"
node --test tool/contracts/generate_market_catalog.test.mjs
node tool/contracts/generate_market_catalog.mjs --check
node tool/contracts/check_migration_contracts.mjs

echo "==> Checking generated schema contract outputs"
node tool/contracts/generate_schema_contracts.mjs
node --test tool/contracts/generate_flutter_form_contract_inventory.test.mjs
node tool/contracts/generate_flutter_form_contract_inventory.mjs --check
node --check tool/contracts/generated/schema_contract_validators.mjs
node tool/contracts/check_schema_type_boundaries.mjs
node tool/contracts/check_schema_fixtures.mjs

echo "==> Checking generated domain classes are current"
node tool/contracts/generate_domain_classes.mjs --check
node --test tool/contracts/generate_domain_classes.test.mjs

echo "==> Checking schema path literals"
node tool/contracts/check_schema_path_literals.mjs

echo "==> Checking Firestore rules semantics against schemas"
node tool/contracts/check_firestore_rules_semantics.mjs

echo "==> Checking profile data tool contract validation"
node --check tool/data/recompute_public_profiles.mjs
node --check functions/scripts/backfill-profile-thumbnails.cjs
node --test tool/lib/firebase_project.test.mjs \
  tool/data/recompute_public_profiles.test.mjs

echo "==> Checking Firestore contract metadata"
node tool/contracts/check_firestore_contract.mjs

echo "==> Checking direct client write contracts against rules"
node tool/contracts/check_client_write_contracts.mjs

echo "==> Checking BigQuery export paths against the Firestore registry"
node tool/contracts/check_bigquery_export_paths.mjs

echo "==> Checking Firestore query/index parity"
node tool/contracts/check_firestore_query_indexes.mjs

echo "==> Checking Firestore read-limit policy"
node tool/contracts/check_firestore_read_limits.mjs

echo "==> Checking Storage contract metadata"
node tool/contracts/check_storage_contract.mjs

echo "==> Checking Firestore data validator syntax"
node --check tool/data/validate_firestore_data.mjs
node --check tool/data/delete_firestore_reviews.mjs

echo "==> Running Functions lint"
npm --prefix functions run lint

echo "==> Running Functions tests"
npm --prefix functions test

echo "==> Running Firestore rules emulator tests"
firebase emulators:exec --project demo-catch-rules --only firestore,storage \
  "npm --prefix functions run test:rules"

echo "==> Running focused Flutter analysis"
node tool/contracts/generate_schema_contracts.mjs
flutter analyze --fatal-infos \
  packages/platform/lib/schema_contracts/generated/callable_request_dtos.g.dart \
  packages/platform/lib/schema_contracts/generated/callables \
  packages/catch_events/lib/data/generated \
  packages/catch_profiles/lib/data/generated \
  packages/catch_organizers/lib/data/organizers_repository.dart \
  packages/catch_organizers/lib/data/organizer_callable_responses.dart \
  packages/catch_organizers/lib/data/organizer_posts_repository.dart \
  packages/catch_profiles/lib/data/image_upload_repository.dart \
  apps/host/lib/onboarding/create_organizer_controller.dart \
  packages/catch_reviews/lib/data/reviews_repository.dart \
  packages/catch_reviews/lib/data/review_callable_adapters.dart \
  packages/catch_events/lib/data/event_repository.dart \
  packages/catch_events/lib/data/event_callable_adapters.dart \
  packages/catch_events/lib/data/event_callable_responses.dart \
  packages/catch_profiles/lib/data/user_profile_repository.dart \
  packages/catch_safety/lib/data/safety_repository.dart \
  packages/catch_payments/lib/data/payment_repository.dart \
  packages/catch_payments/lib/data/payment_history_repository.dart \
  packages/catch_payments/lib/data/payment_callable_requests.dart \
  packages/catch_payments/lib/data/payment_callable_responses.dart \
  packages/catch_events/lib/data/places_repository.dart \
  packages/catch_events/lib/data/places_callable_requests.dart \
  packages/catch_events/lib/data/places_callable_responses.dart \
  packages/catch_connections/lib/data/match_repository.dart \
  packages/catch_live/lib/data/event_success_callable_responses.dart \
  packages/catch_live/lib/data/event_success_repository.dart \
  packages/catch_profiles/lib/data/public_profile_repository.dart \
  packages/platform/test/schema_contracts/schema_contracts_generated_test.dart \
  test/architecture/callable_dto_contracts_test.dart \
  test/architecture/domain_fixture_parity_test.dart \
  packages/catch_profiles/test/domain/update_user_profile_patch_test.dart \
  packages/catch_organizers/test/domain/update_organizer_patch_test.dart \
  packages/catch_organizers/test/data/organizers_repository_test.dart \
  packages/catch_profiles/test/data/image_upload_repository_test.dart \
  packages/catch_reviews/test/data/reviews_repository_test.dart \
  packages/catch_events/test/data/event_repository_test.dart \
  packages/catch_profiles/test/data/user_profile_repository_test.dart \
  packages/catch_safety/test/data/safety_repository_test.dart \
  packages/catch_payments/test/data/payment_repository_test.dart \
  packages/catch_payments/test/data/payment_history_repository_test.dart \
  packages/catch_events/test/data/places_repository_test.dart \
  packages/catch_live/test/data/event_success_repository_test.dart \
  packages/catch_profiles/test/data/public_profile_repository_test.dart

echo "==> Running focused Flutter tests"
node tool/test/run_flutter_tests.mjs \
  packages/platform/test/schema_contracts/schema_contracts_generated_test.dart \
  test/architecture/callable_dto_contracts_test.dart \
  test/architecture/domain_fixture_parity_test.dart \
  packages/catch_profiles/test/domain/update_user_profile_patch_test.dart \
  packages/catch_organizers/test/domain/update_organizer_patch_test.dart \
  packages/catch_organizers/test/data/organizers_repository_test.dart \
  packages/catch_profiles/test/data/image_upload_repository_test.dart \
  packages/catch_reviews/test/data/reviews_repository_test.dart \
  packages/catch_events/test/data/event_repository_test.dart \
  packages/catch_profiles/test/data/user_profile_repository_test.dart \
  packages/catch_safety/test/data/safety_repository_test.dart \
  packages/catch_payments/test/data/payment_repository_test.dart \
  packages/catch_payments/test/data/payment_history_repository_test.dart \
  packages/catch_events/test/data/places_repository_test.dart \
  packages/catch_live/test/data/event_success_repository_test.dart \
  packages/catch_profiles/test/data/public_profile_repository_test.dart

echo "Data contract checks passed."
