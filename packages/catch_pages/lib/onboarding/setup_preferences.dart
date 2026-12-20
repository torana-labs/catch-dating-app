/// The kinds of plan setup offers on its Likes step.
///
/// A pick only orders what the app shows first; it never hides a format.
/// Until the profile carries these picks they live in the setup draft (see
/// `OnboardingProfileDraft.formats`).
enum SetupFormat {
  quizzes,
  socialRuns,
  suppers,
  racketSports,
  parties,
  workshops,
}

/// When someone is usually free, from the Likes step.
enum SetupFreeTime { weekdayEvenings, weekendMornings, weekendNights, whenever }
