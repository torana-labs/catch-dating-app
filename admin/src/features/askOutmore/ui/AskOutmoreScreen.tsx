import {CatchButton, CatchEmptyState, CatchIndexRow, CatchPageTabBar, CatchPaneLayout, CatchStack, CatchText, CatchWorkspaceHeader} from "@catch/web-ui";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {AskOutmoreQuestion, AskOutmoreShow} from "../api/askOutmoreRepository";
import type {AskOutmoreController} from "../controllers/useAskOutmoreController";

const outcomes: Record<AskOutmoreQuestion["outcome"], string> = {
  answered: "Answered",
  not_in_pages: "No page answers it",
  not_supported: "Its answer went beyond our pages, so it wasn't shown",
  wants_person: "Wanted a person",
  off_topic: "Not about hosting",
  unavailable: "Couldn't answer then",
};

const tabs: {value: AskOutmoreShow; label: string}[] = [
  {value: "unanswered", label: "Not answered"},
  {value: "answered", label: "Answered"},
  {value: "all", label: "All"},
];

const empty: Record<AskOutmoreShow, string> = {
  unanswered: "Every question so far was answered from our pages.",
  answered: "No question has been answered yet.",
  all: "No one has asked anything yet.",
};

const dollars = (micros: number) => `US$${(micros / 1_000_000).toLocaleString("en-US", {minimumFractionDigits: 2, maximumFractionDigits: 2})}`;

function Question({question}: {question: AskOutmoreQuestion}) {
  return (
    <CatchIndexRow
      body={question.answer ?? undefined}
      density="regular"
      meta={[outcomes[question.outcome], shortDateLabel(question.at)].join(" · ")}
      subtitle={[`Asked on ${question.path}`, question.city, question.format,
        question.sources.length ? `From ${question.sources.map((source) => source.path).join(", ")}` : null].filter(Boolean).join(" · ")}
      title={question.question}
      wrap
    />
  );
}

function Questions({controller}: {controller: AskOutmoreController}) {
  const {questions, loadState, show} = controller;
  if (loadState === "loading") return <CatchText as="p" tone="secondary" variant="body-small">Loading questions…</CatchText>;
  if (loadState === "error") {
    return <CatchEmptyState title="Questions could not be loaded" message="Check your connection and try again."
      actions={<CatchButton label="Try again" onPressed={controller.retry} size="sm" variant="secondary" />} />;
  }
  if (questions.length === 0) return <CatchEmptyState title="Nothing here" message={empty[show]} />;
  return (
    <CatchStack gap={16}>
      <CatchStack gap={0}>{questions.map((question) => <Question key={question.questionId} question={question} />)}</CatchStack>
      {controller.more ? <CatchStack align="start"><CatchButton label="Show more" onPressed={controller.more} variant="secondary" /></CatchStack> : null}
    </CatchStack>
  );
}

/**
 * Website questions: what people asked the website's assistant. The questions no
 * page answered come first, because they say what the pages should explain.
 * Every line is a stranger's words, shown and never acted on.
 */
export function AskOutmoreScreen({controller}: {controller: AskOutmoreController}) {
  const {status} = controller;
  return (
    <>
      <CatchWorkspaceHeader note="what people asked on the website" title="Website questions" />
      <CatchPaneLayout
        main={(
          <CatchStack gap={20}>
            {status ? (
              <CatchText as="p" tone="secondary" variant="body-small">
                {status.on ? "On" : "Off"}{` · ${dollars(status.month.spentMicros)} of ${dollars(status.month.capMicros)} spent this month. `}
                Questions are deleted after 90 days. Phone numbers and emails are removed.
              </CatchText>
            ) : null}
            <CatchPageTabBar fill={false} label="Which questions" options={tabs} selected={controller.show} size="sm" onChanged={(value) => controller.setShow(value as AskOutmoreShow)} />
            <Questions controller={controller} />
          </CatchStack>
        )}
        pattern="feed"
      />
    </>
  );
}
