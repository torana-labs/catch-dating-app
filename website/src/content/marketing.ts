export interface ActivityMeta {
  label: string;
  token: string;
  short: string;
}

export const activityMeta: Record<string, ActivityMeta> = {
  socialRun: {
    label: "Social run",
    token: "var(--catch-activity-social-run-accent)",
    short: "SR",
  },
  running: {
    label: "Running",
    token: "var(--catch-activity-running-accent)",
    short: "RN",
  },
  dinner: {
    label: "Dinner",
    token: "var(--catch-activity-dinner-accent)",
    short: "DN",
  },
  singlesMixer: {
    label: "Social mixer",
    token: "var(--catch-activity-singles-mixer-accent)",
    short: "MX",
  },
  pubQuiz: {
    label: "Pub quiz",
    token: "var(--catch-activity-pub-quiz-accent)",
    short: "QZ",
  },
  racket: {
    label: "Racket sport",
    token: "var(--catch-activity-padel-accent)",
    short: "RK",
  },
  open: {
    label: "Open format",
    token: "var(--catch-activity-open-activity-accent)",
    short: "OP",
  },
};
