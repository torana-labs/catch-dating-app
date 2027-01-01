import 'package:flutter/widgets.dart';

/// Presentation model for the flagship profile surface ([ProfileBody]).
///
/// Pure and fixture-friendly so the surface can be golden-tested without a real
/// `PublicProfile`. The real data is mapped on at integration time via
/// `profileViewFromPublicProfile` (see `profile_view_mapper.dart`).
///
/// A profile is a photo hero plus an ordered list of [ProfileSectionData]s.
@immutable
class ProfileView {
  const ProfileView({
    required this.name,
    required this.age,
    this.heroPhotoUrl,
    this.kicker,
    this.metaLine,
    this.sections = const <ProfileSectionData>[],
  });

  final String name;

  final int age;

  /// Hero image, a network URL or a bundled asset path; null renders the
  /// system image fallback.
  final String? heroPhotoUrl;

  /// One small line over the name, e.g. "Was at · Sundowner 5K".
  final String? kicker;

  /// The line under the name, e.g. "Designer · Bandra".
  final String? metaLine;

  /// Ordered body sections (compatibility, prompts, running, photos, details…).
  final List<ProfileSectionData> sections;
}

/// One body block.
@immutable
sealed class ProfileSectionData {
  const ProfileSectionData();
}

/// "What you have in common" — compatibility reasons + confidence signals.
class ProfileCompatibilitySectionData extends ProfileSectionData {
  const ProfileCompatibilitySectionData({
    required this.title,
    required this.reasons,
    this.confidence = const <String>[],
  });

  final String title;
  final List<String> reasons;
  final List<String> confidence;
}

/// A prompt: the question as the section title, the answer as lead text.
class ProfilePromptSectionData extends ProfileSectionData {
  const ProfilePromptSectionData({
    required this.question,
    required this.answer,
  });

  final String question;
  final String answer;
}

/// A standalone profile photo, optionally with its photo prompt caption.
class ProfilePhotoSectionData extends ProfileSectionData {
  const ProfilePhotoSectionData({required this.imageUrl, this.caption});

  /// A network URL or a bundled asset path.
  final String? imageUrl;
  final String? caption;
}

/// A titled group of facts (details, lifestyle).
class ProfileFactsSectionData extends ProfileSectionData {
  const ProfileFactsSectionData({required this.title, required this.facts});

  final String title;
  final List<ProfileFact> facts;
}

/// What was asked and what they answered: "Height", "178 cm".
typedef ProfileFact = ({String label, String value});
