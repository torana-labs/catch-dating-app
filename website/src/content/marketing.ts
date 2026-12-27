export interface ActivityMeta {
  label: string;
  token: string;
}

export const activityMeta: Record<string, ActivityMeta> = {
  socialRun: {
    label: "Social run",
    token: "var(--catch-activity-social-run-accent)",
  },
  running: {
    label: "Running",
    token: "var(--catch-activity-running-accent)",
  },
  dinner: {
    label: "Dinner",
    token: "var(--catch-activity-dinner-accent)",
  },
  singlesMixer: {
    label: "Social mixer",
    token: "var(--catch-activity-singles-mixer-accent)",
  },
  pubQuiz: {
    label: "Pub quiz",
    token: "var(--catch-activity-pub-quiz-accent)",
  },
  racket: {
    label: "Racket sport",
    token: "var(--catch-activity-padel-accent)",
  },
  open: {
    label: "Open format",
    token: "var(--catch-activity-open-activity-accent)",
  },
};
