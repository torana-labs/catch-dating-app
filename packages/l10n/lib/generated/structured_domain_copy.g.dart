// GENERATED CODE - DO NOT EDIT.
// Source: copy/structured_domain_copy_en.json

abstract final class StructuredDomainCopy {
  static const eventTitleMorning = 'Morning';
  static const eventTitleAfternoon = 'Afternoon';
  static const eventTitleEvening = 'Evening';
  static const eventTitleDateSeparator = ' · ';
  static const chatTitle = 'Chat';
  static const chatHostConversationTitle = 'Host conversation';
  static const chatCrossPathsEventPlanReady = 'Event plan ready';
  static const chatSuvbotTitle = 'Suvbot';
  static const chatUnknownDisplayName = 'Unknown';
  static const eventSuccessAssignmentRound = 'Round';
  static const eventSuccessPlannedBreak = 'Planned break.';
  static const profilePromptFallbackAnswer = 'Answer this prompt.';
  static const photoPromptFallbackChoose = 'Choose a prompt.';
  static const profileValidationDisplayName = 'Display name';
  static const profileValidationEmail = 'Email';
  static const profileInsightComplete = 'Complete profile';
  static const profileInsightSharedEventPrefix = 'Met at';
  static const profileInsightEasyOpeners = 'Easy openers';
  static const eventSuccessSocialIntensityLightLabel = 'Light';
  static const eventSuccessSocialIntensityLightDescription =
      'Small nudges that keep the activity primary.';
  static const eventSuccessSocialIntensityGuidedLabel = 'Guided';
  static const eventSuccessSocialIntensityGuidedDescription =
      'Host-led prompts and small group structure.';
  static const eventSuccessSocialIntensityStructuredLabel = 'Structured';
  static const eventSuccessSocialIntensityStructuredDescription =
      'Planned rotations, teams, or timed moments.';
  static const eventSuccessSocialIntensityRevealLedLabel = 'Reveal-led';
  static const eventSuccessSocialIntensityRevealLedDescription =
      'Short questions, conversation clues, and live reveal moments.';
  static const eventSuccessStageBefore = 'Before';
  static const eventSuccessStageArrival = 'Arrival';
  static const eventSuccessStageOpening = 'Opening';
  static const eventSuccessStageActivity = 'Activity';
  static const eventSuccessStageMixing = 'Mixing';
  static const eventSuccessStageClosing = 'Closing';
  static const eventSuccessStageAfter = 'After';
  static const eventSuccessStageHostDebrief = 'Host debrief';
  static const eventSuccessLayerEventStructureLabel = 'Event structure';
  static const eventSuccessLayerEventStructureDescription =
      'Defines the format, units, cadence, and live flow.';
  static const eventSuccessLayerRosterAttendanceLabel = 'Roster and attendance';
  static const eventSuccessLayerRosterAttendanceDescription =
      'Keeps booking, arrival, eligibility, and waitlist state reliable.';
  static const eventSuccessLayerAssignmentsLabel = 'Assignments';
  static const eventSuccessLayerAssignmentsDescription =
      'Creates pods, pairs, teams, tables, rotations, and breaks.';
  static const eventSuccessLayerCompatibilityLabel = 'Compatibility';
  static const eventSuccessLayerCompatibilityDescription =
      'Uses short answers and preferences to create better reveal clues.';
  static const eventSuccessLayerLiveRevealLabel = 'Live reveal';
  static const eventSuccessLayerLiveRevealDescription =
      'Creates countdowns, clues, synchronized reveals, and anticipation.';
  static const eventSuccessLayerConversationLabel = 'Conversation prompts';
  static const eventSuccessLayerConversationDescription =
      'Provides live prompts and first-message openers from shared context.';
  static const eventSuccessLayerHostFacilitationLabel = 'Host facilitation';
  static const eventSuccessLayerHostFacilitationDescription =
      'Lets attendees explicitly ask the host for live help without exposing private picks.';
  static const eventSuccessLayerHostCoachLabel = 'Host coach';
  static const eventSuccessLayerHostCoachDescription =
      'Turns event outcomes into clear advice for the next event.';
  static const eventSuccessLayerSafetyLabel = 'Safety layer';
  static const eventSuccessLayerSafetyDescription =
      'Applies blocks, reports, visibility, and opt-outs everywhere.';
  static const eventSuccessUnitWholeGroupLabel = 'Whole group';
  static const eventSuccessUnitPodsLabel = 'Pods';
  static const eventSuccessUnitPairsLabel = 'Pairs';
  static const eventSuccessUnitTeamsLabel = 'Teams';
  static const eventSuccessUnitTablesLabel = 'Tables';
  static const eventSuccessUnitWholeGroupSingular = 'group';
  static const eventSuccessUnitPodSingular = 'pod';
  static const eventSuccessUnitPairSingular = 'pair';
  static const eventSuccessUnitTeamSingular = 'team';
  static const eventSuccessUnitTableSingular = 'table';
  static const eventSuccessUnitWholeGroupSetupHint =
      'Everyone stays in one shared flow; prompts happen at planned pauses.';
  static const eventSuccessUnitPodsSetupHint =
      'Small groups make arrival and first conversations less awkward.';
  static const eventSuccessUnitPairsSetupHint =
      'Pairings work for racket sports, speed rounds, and direct rotations.';
  static const eventSuccessUnitTeamsSetupHint =
      'Teams fit quizzes and collaborative activities with shared goals.';
  static const eventSuccessUnitTablesSetupHint =
      'Tables fit dinners and seated formats where movement is limited.';
  static const eventSuccessUnitWholeGroupPeoplePerLabel = 'Attendance target';
  static const eventSuccessUnitPodsPeoplePerLabel = 'People per pod';
  static const eventSuccessUnitPairsPeoplePerLabel = 'People per pair';
  static const eventSuccessUnitTeamsPeoplePerLabel = 'People per team';
  static const eventSuccessUnitTablesPeoplePerLabel = 'People per table';
  static const eventSuccessUnitWholeGroupCountLabel = 'Group count';
  static const eventSuccessUnitPodsCountLabel = 'Pod count';
  static const eventSuccessUnitPairsCountLabel = 'Pair count';
  static const eventSuccessUnitTeamsCountLabel = 'Team count';
  static const eventSuccessUnitTablesCountLabel = 'Table count';
  static const eventSuccessRepeatAvoid = 'Avoid repeats';
  static const eventSuccessRepeatAllowWhenExhausted =
      'Allow when rounds run long';
  static const eventSuccessAttributePace = 'Pace';
  static const eventSuccessAttributeSkill = 'Skill';
  static const eventSuccessAttributeRole = 'Role';
  static const eventSuccessAttributeGender = 'Gender (opt-in)';
  static const eventSuccessAttributeAgeBand = 'Age band (opt-in)';
  static const eventSuccessRecommendationDefaultOn = 'Default on';
  static const eventSuccessRecommendationRecommended = 'Recommended';
  static const eventSuccessRecommendationOptional = 'Optional';
  static const eventSuccessRecommendationAdvanced = 'Advanced';
  static const eventSuccessRecommendationUnavailable = 'Unavailable';
  static const eventSuccessPromptPacePods =
      'Find someone running your pace and ask what route they want to try next.';
  static const eventSuccessPromptPairedRotations =
      'Find your next partner and ask what they are hoping to play next.';
  static const eventSuccessPromptTeamRotations =
      'Find someone on your team and ask what brought them here.';
  static const eventSuccessPromptSeatedTable =
      'Ask someone at your table what made them say yes to tonight.';
  static const eventSuccessPromptFreeFormMixer =
      'Find someone nearby and ask what answer from tonight surprised them.';
  static const eventSuccessPromptRouteStops =
      'On the way to the next stop, ask someone which stop they would come back to.';
  static const eventSuccessPromptOpenFormat =
      'Find someone near you and ask what brought them here.';
  static const eventSuccessDefaultHostGoal =
      'Help attendees meet at least two new people.';
  static const hostRevenueReportSubjectPrefix = 'Revenue report: ';
  static const hostOpsReportSubjectPrefix = 'Ops report: ';
  static const hostDefaultDisplayName = 'Outmore Host';
  static const profileValidationPhone = 'Phone';
  static const profileValidationPrompt = 'Prompt';
  static const profileValidationRequiredSuffix = ' is required';
  static const profileValidationMaxLengthInfix = ' must be ';
  static const profileValidationCharactersOrFewerSuffix =
      ' characters or fewer';
  static const profileValidationInvalidEmail = 'Enter a valid email';
  static const profileValidationInvalidInstagram =
      'Enter a valid Instagram handle';
  static const profileValidationSelectDateOfBirth =
      'Please select your date of birth';
  static const profileValidationYearsOldSuffix = ' years old';
  static const profileValidationMinimumAgePrefix = 'You must be at least ';
}
