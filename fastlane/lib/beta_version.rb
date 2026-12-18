# frozen_string_literal: true

# Picks the marketing version for an iOS beta build.
#
# TestFlight refuses a build whose marketing version Apple has already
# approved, or that is no higher than the last approved one ("must contain a
# higher version than that of the previously approved version", "Invalid
# Pre-Release Train"). The pubspec version is therefore a floor: when App
# Store Connect already has that version (or a higher one) in review, approved,
# waiting to be released or live, the beta uses the next patch version after
# the highest of them instead of failing. Host failed every nightly for days
# after 1.0.6 and again after 1.0.7 were approved, until someone bumped the
# pubspec by hand.
#
# Pure Ruby with no fastlane dependency, so fastlane/test/beta_version_test.rb
# runs with plain `ruby`.
module BetaVersion
  VERSION_PATTERN = /\A\d+(?:\.\d+){0,2}\z/.freeze

  # App Store version states (the deprecated appStoreState and its successor
  # appVersionState) in which Apple has the version under review or has
  # approved it. Rejected, developer-rejected and in-preparation versions stay
  # open for new builds, so they do not count.
  CLOSED_STATES = %w[
    WAITING_FOR_REVIEW IN_REVIEW
    PENDING_APPLE_RELEASE PENDING_DEVELOPER_RELEASE PENDING_CONTRACT
    ACCEPTED PROCESSING_FOR_APP_STORE PROCESSING_FOR_DISTRIBUTION
    READY_FOR_SALE READY_FOR_DISTRIBUTION PREORDER_READY_FOR_SALE
    REPLACED_WITH_NEW_VERSION DEVELOPER_REMOVED_FROM_SALE REMOVED_FROM_SALE
  ].freeze

  Choice = Struct.new(:version, :pubspec_version, :blocking_version, :blocking_state, keyword_init: true) do
    def moved?
      version != pubspec_version
    end

    # One line for the job summary and the lane log.
    def reason
      if moved?
        "pubspec has #{pubspec_version}, but App Store Connect already has #{blocking_version} " \
          "(#{blocking_state}), so this beta uses the next patch version, #{version}"
      elsif blocking_version
        "pubspec version #{version} is above the highest reviewed or approved version, #{blocking_version} (#{blocking_state})"
      else
        "pubspec version #{version}; App Store Connect has no reviewed or approved version yet"
      end
    end
  end

  module_function

  # Version strings as [major, minor, patch]. Apple and Flutter both allow
  # one to three numeric parts; missing parts count as zero.
  def parts(version)
    raise ArgumentError, "not a marketing version: #{version.inspect}" unless version.to_s.match?(VERSION_PATTERN)

    numbers = version.to_s.split(".").map(&:to_i)
    numbers + [0] * (3 - numbers.size)
  end

  def next_patch(version)
    major, minor, patch = parts(version)
    "#{major}.#{minor}.#{patch + 1}"
  end

  # pubspec_version: the app's pubspec.yaml marketing version.
  # store_versions: [{version:, states: [appStoreState, appVersionState]}] for
  # every iOS App Store version of the app. Entries with an unparseable
  # version string are ignored.
  def choose(pubspec_version, store_versions)
    floor = parts(pubspec_version)
    closed = store_versions.filter_map do |entry|
      state = Array(entry[:states]).compact.map(&:to_s).find { |s| CLOSED_STATES.include?(s) }
      next unless state && entry[:version].to_s.match?(VERSION_PATTERN)

      [entry[:version].to_s, state]
    end
    highest = closed.max_by { |version, _| parts(version) }
    return Choice.new(version: pubspec_version, pubspec_version: pubspec_version) unless highest

    blocking_version, blocking_state = highest
    version = (floor <=> parts(blocking_version)).positive? ? pubspec_version : next_patch(blocking_version)
    Choice.new(version: version, pubspec_version: pubspec_version,
               blocking_version: blocking_version, blocking_state: blocking_state)
  end
end
