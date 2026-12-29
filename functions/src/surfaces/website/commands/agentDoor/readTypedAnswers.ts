import {Timestamp} from "firebase-admin/firestore";
import {previewEventAssignmentFeaturesHandler} from
  "../../../../domain/live/eventSuccess/assignmentFeatureActions";
import {loadTypedAnswerQuestions} from
  "../../../../domain/live/eventSuccess/typedAnswerQuestions";
import {agentEvent, agentRateLimit, memberRequest, only,
  type AgentReadHandler} from "./readKit";
import {contactsGranted, hideContacts} from "./readPeople";
import {AgentDoorRefusal} from "./refusal";

// What guests typed under "Other" on the questions an event groups by
// (README.md, Reads). It counts guests and never names one.

export const getTypedAnswers: AgentReadHandler = async (context, input) => {
  only(input, ["eventId"]);
  const {eventId} = await agentEvent(context, input);
  const granted = contactsGranted(context);
  const answer = (questions: object[]) =>
    ({eventId, questions, contactDetails: granted});
  // An event that never had a plan has nothing to group by.
  if (!(await context.db.collection("eventSuccessPlans").doc(eventId).get())
    .exists) return answer([]);
  const {questions} = await loadTypedAnswerQuestions((data) =>
    previewEventAssignmentFeaturesHandler(memberRequest(context, {...data}), {
      db: () => context.db, now: () => Timestamp.fromDate(context.now),
      rateLimit: agentRateLimit}), eventId);
  if (!questions) {
    throw new AgentDoorRefusal("The person who connected you can't see " +
      "guests' answers.");
  }
  const shown = (value: string) => granted || hideContacts(value) === value;
  const rows = questions.map((item) => ({
    featureId: item.featureId, question: item.question,
    choices: item.options.map((option) => option.label),
    groups: item.groups.filter((group) => shown(group.label))
      .map((group) => ({name: group.label,
        answers: group.answers.filter(shown)})),
    unsortedGuests: item.unsortedGuestCount,
    unsorted: item.unsorted.filter(({answer}) => shown(answer))
      .map(({answer, guestCount}) => ({answer, guests: guestCount})),
  }));
  // Nobody is named, but each answer is still what a person wrote.
  await context.meter.people(rows.reduce((sum, row) => sum +
    row.unsorted.reduce((guests, item) => guests + item.guests, 0) +
    row.groups.reduce((answers, group) => answers + group.answers.length, 0),
  0));
  return answer(rows);
};
