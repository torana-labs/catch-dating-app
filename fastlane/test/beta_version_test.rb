# frozen_string_literal: true

# ruby fastlane/test/beta_version_test.rb
require "minitest/autorun"
require_relative "../lib/beta_version"

class BetaVersionTest < Minitest::Test
  def store(*pairs)
    pairs.map { |version, *states| { version: version, states: states } }
  end

  def test_keeps_the_pubspec_version_when_nothing_is_reviewed_or_approved
    choice = BetaVersion.choose("1.0.0", [])
    assert_equal "1.0.0", choice.version
    refute choice.moved?
    assert_match(/no reviewed or approved version/, choice.reason)
  end

  def test_keeps_the_pubspec_version_above_the_live_version
    choice = BetaVersion.choose("1.0.8", store(["1.0.7", "READY_FOR_SALE", "READY_FOR_DISTRIBUTION"]))
    assert_equal "1.0.8", choice.version
    refute choice.moved?
  end

  # The 17 Dec 2026 case: Host 1.0.7 approved, pubspec still 1.0.7.
  def test_moves_past_an_approved_pubspec_version
    choice = BetaVersion.choose("1.0.7", store(["1.0.6", "REPLACED_WITH_NEW_VERSION"], ["1.0.7", "READY_FOR_SALE"]))
    assert_equal "1.0.8", choice.version
    assert choice.moved?
    assert_equal "1.0.7", choice.blocking_version
    assert_match(/pubspec has 1\.0\.7.*1\.0\.7 \(READY_FOR_SALE\).*1\.0\.8/, choice.reason)
  end

  def test_moves_past_every_closed_state
    %w[WAITING_FOR_REVIEW IN_REVIEW PENDING_DEVELOPER_RELEASE PENDING_APPLE_RELEASE ACCEPTED
       PROCESSING_FOR_APP_STORE READY_FOR_DISTRIBUTION].each do |state|
      assert_equal "1.0.8", BetaVersion.choose("1.0.7", store(["1.0.7", state])).version, state
    end
  end

  def test_open_states_do_not_block
    %w[PREPARE_FOR_SUBMISSION REJECTED DEVELOPER_REJECTED METADATA_REJECTED INVALID_BINARY READY_FOR_REVIEW].each do |state|
      assert_equal "1.0.7", BetaVersion.choose("1.0.7", store(["1.0.7", state])).version, state
    end
  end

  def test_either_state_field_can_close_a_version
    assert_equal "1.0.8", BetaVersion.choose("1.0.7", store(["1.0.7", nil, "READY_FOR_DISTRIBUTION"])).version
  end

  def test_moves_past_the_highest_closed_version_not_just_the_pubspec
    choice = BetaVersion.choose("1.0.7", store(["1.0.7", "READY_FOR_SALE"], ["1.0.8", "WAITING_FOR_REVIEW"]))
    assert_equal "1.0.9", choice.version
    assert_equal "1.0.8", choice.blocking_version
  end

  def test_a_pubspec_below_the_live_version_still_builds
    assert_equal "1.1.1", BetaVersion.choose("1.0.9", store(["1.1.0", "READY_FOR_SALE"])).version
  end

  def test_short_versions_compare_and_bump_as_three_parts
    assert_equal "1.1.1", BetaVersion.choose("1.1", store(["1.1", "READY_FOR_SALE"])).version
    assert_equal "2", BetaVersion.choose("2", store(["1.9.9", "READY_FOR_SALE"])).version
  end

  def test_compares_numerically
    assert_equal "1.0.11", BetaVersion.choose("1.0.9", store(["1.0.10", "READY_FOR_SALE"])).version
  end

  def test_ignores_unparseable_store_versions
    assert_equal "1.0.7", BetaVersion.choose("1.0.7", store(["1.0.7-beta", "READY_FOR_SALE"])).version
  end

  def test_rejects_an_unparseable_pubspec_version
    assert_raises(ArgumentError) { BetaVersion.choose("1.0.7.1", []) }
  end
end
