import {CatchButton, CatchField, CatchStack, CatchText} from "@catch/web-ui";
import {useState} from "react";
import {interpolateContent as fill} from "@content/interpolate";
import {eventReviewCopy as copy} from "../../../content/eventReview";
import {majorAmount, parseMajorAmount} from "../../../content/markets/money";
import type {EventRunPlan} from "../../../shared/firebase/firebase";
import type {EventPlanController} from "../controllers/useEventPlanController";
import {answersOf, changedFields, contestsOf, newQuestion, progressionAs, questionDrafts, questionsChange, resultFor, ruleChoices, ruleFor, withRule,
  type ContestKind, type ContestProgression, type PlanChange, type QuestionDraft, type RuleMode} from "../model/eventPlanModel";
import {currencyOf, type ReviewedEvent} from "../model/eventReviewModel";
import {NumberRow, PlanEditor, SwitchField} from "./EventPlanEditor";

type PartProps = {plan: EventPlanController; run: EventRunPlan};

const wholeNumber = (text: string, min: number, max: number): number | null => {
  const value = /^\d+$/u.test(text.trim()) ? Number(text) : null;
  return value !== null && value >= min && value <= max ? value : null;
};
const policies = ["flexible", "standard", "strict"] as const;

/** The name, time, price and words. The exact place has its own section. */
export function EventEditor({event, plan}: {event: ReviewedEvent; plan: EventPlanController}) {
  const {details} = copy;
  const {terms} = event;
  const currency = currencyOf(event);
  const [name, setName] = useState(event.name);
  const [date, setDate] = useState(event.localDate);
  const [time, setTime] = useState(event.localStartTime);
  const [length, setLength] = useState(event.durationMinutes === null ? "" : String(event.durationMinutes));
  const [activity, setActivity] = useState(event.activity);
  const [price, setPrice] = useState(terms ? majorAmount(terms.priceMinor, currency) : "");
  const [places, setPlaces] = useState(terms ? String(terms.capacity) : "");
  const [policy, setPolicy] = useState<(typeof policies)[number] | null>(policies.find((item) => item === terms?.policy) ?? null);
  const [description, setDescription] = useState(event.description ?? "");
  const [tried, setTried] = useState(false);
  const minutes = wholeNumber(length, 15, 4320);
  const capacity = wholeNumber(places, 1, 1000);
  const priceMinor = parseMajorAmount(price, currency);
  const wrong = (text: string, value: number | null) => tried && text.trim() && value === null ? details.invalid : null;
  const needed = (text: string) => tried && !text.trim() ? details.required : null;
  const change = (): PlanChange | null => {
    setTried(true);
    if (!name.trim() || !date || !time) return null;
    if ((length.trim() && minutes === null) || (places.trim() && capacity === null) || (price.trim() && priceMinor === null)) return null;
    return changedFields({name: name.trim(), localDate: date, localStartTime: time, description: description.trim(),
      ...(minutes === null ? {} : {durationMinutes: minutes}),
      ...(activity ? {activity: activity as NonNullable<PlanChange["activity"]>} : {}),
      ...(capacity === null ? {} : {capacity}), ...(priceMinor === null ? {} : {priceMinor}),
      ...(priceMinor && policy ? {cancellationPolicy: policy} : {})},
    {name: event.name, localDate: event.localDate, localStartTime: event.localStartTime, description: event.description ?? "",
      durationMinutes: event.durationMinutes ?? undefined, activity: (event.activity ?? undefined) as PlanChange["activity"],
      capacity: terms?.capacity, priceMinor: terms?.priceMinor, cancellationPolicy: policies.find((item) => item === terms?.policy)});
  };
  return <PlanEditor change={change} plan={plan} title={details.title}>
    <CatchField errorText={needed(name)} maxLength={120} onChanged={setName} recipe="input" required title={details.name} value={name} />
    <CatchField errorText={needed(date)} keyboardType="date" onChanged={setDate} recipe="input" required title={details.date} value={date} />
    <CatchField errorText={needed(time)} keyboardType="time" onChanged={setTime} recipe="input" required title={details.time} value={time} />
    <CatchField errorText={wrong(length, minutes)} keyboardType="number" onChanged={setLength} recipe="input" suffixText={details.lengthUnit}
      title={details.length} value={length} />
    <CatchField hintText={details.choose} itemLabelBuilder={(item: string) => copy.activities[item as keyof typeof copy.activities]}
      onChanged={setActivity} recipe="select" title={details.activity} value={activity} values={Object.keys(copy.activities)} />
    <CatchField errorText={wrong(price, priceMinor)} helperText={details.priceHint} keyboardType="decimal" onChanged={setPrice}
      prefixText={currency} recipe="input" title={details.priceEach} value={price} />
    <CatchField errorText={wrong(places, capacity)} helperText={details.placesHint} keyboardType="number" onChanged={setPlaces} recipe="input"
      title={details.places} value={places} />
    {priceMinor ? <CatchField hintText={details.choose} itemLabelBuilder={(item: (typeof policies)[number]) => copy.refunds[item]}
      onChanged={setPolicy} recipe="select" title={details.refunds} value={policy} values={policies} /> : null}
    <CatchField maxLength={2000} maxLines={8} minLines={3} onChanged={setDescription} recipe="input" title={details.description}
      value={description} />
  </PlanEditor>;
}

const entryKinds = ["person", "pair", "team"] as const;

/** Who signs up together, and what the groups go by. */
export function GroupsEditor({plan, run}: PartProps) {
  const {groups} = copy;
  const [entry, setEntry] = useState(run.entry);
  const [rules, setRules] = useState(run.rules);
  const choose = (kind: (typeof entryKinds)[number] | null) => {
    if (!kind || kind === entry.kind) return;
    const [minMembers, maxMembers] = {person: [1, 1], pair: [2, 2], team: [2, 4]}[kind];
    setEntry({kind, minMembers, maxMembers, placeSolo: true});
    // Rules put people into pairs or teams, so they go when there are none.
    if (kind === "person" && contestsOf(run)) setRules([]);
  };
  const grouped = entry.kind !== "person" || contestsOf(run) === null;
  return <PlanEditor change={() => ({entry, rules})} plan={plan} title={groups.title}>
    <CatchField itemLabelBuilder={(kind: (typeof entryKinds)[number]) => groups.kinds[kind]} onChanged={choose} recipe="select" title={groups.entry}
      value={entry.kind} values={entryKinds} />
    {entry.kind === "team" ? <CatchStack>
      <NumberRow max={entry.maxMembers} min={2} onChanged={(minMembers) => setEntry({...entry, minMembers})} title={groups.smallest} value={entry.minMembers} />
      <NumberRow max={20} min={entry.minMembers} onChanged={(maxMembers) => setEntry({...entry, maxMembers})} title={groups.largest} value={entry.maxMembers} />
    </CatchStack> : null}
    {entry.kind === "person" ? null :
      <SwitchField onChanged={(placeSolo) => setEntry({...entry, placeSolo})} title={groups.placeSolo} value={entry.placeSolo} />}
    {grouped ? <CatchStack aria-label={groups.rules} gap={12} role="group">
      <CatchText as="h3" variant="title-row">{groups.rules}</CatchText>
      {ruleChoices(run).map(({fact, label, modes}) => <CatchField hintText={groups.modes.none} itemLabelBuilder={(mode: RuleMode) => groups.modes[mode]}
        key={`${fact.source} ${fact.key}`} onChanged={(mode) => setRules(withRule(rules, fact, mode))} recipe="select" title={label}
        value={ruleFor(rules, fact)?.mode ?? null} values={modes} />)}
    </CatchStack> : null}
  </PlanEditor>;
}

const formats = ["pools", "knockout", "poolsThenKnockout", "turns"] as const;

/** The matches or turns, their courts and what is scored. */
export function RunEditor({plan, run, contests}: PartProps & {contests: ContestProgression}) {
  const words = copy.run;
  const [progression, setProgression] = useState(contests);
  const [result, setResult] = useState(run.result);
  const [courts, setCourts] = useState(run.courts ?? 1);
  const choose = (kind: ContestKind | null) => {
    if (!kind) return;
    setProgression(progressionAs(kind, progression));
    setResult(resultFor(kind, result));
  };
  const turns = progression.kind === "turns";
  return <PlanEditor change={() => ({progression, result, ...(turns ? {} : {courts})})} plan={plan} title={words.title}>
    <CatchField itemLabelBuilder={(kind: ContestKind) => words.options[kind]} onChanged={choose} recipe="select" title={words.format}
      value={progression.kind} values={formats} />
    <CatchStack>
      {turns ? null : <NumberRow max={50} min={1} onChanged={setCourts} title={words.courts} value={courts} />}
      {"poolSize" in progression ? <NumberRow max={12} min={3} title={words.poolSize} value={progression.poolSize}
        onChanged={(poolSize) => setProgression("advancePerPool" in progression ?
          {...progression, poolSize, advancePerPool: Math.min(progression.advancePerPool, poolSize - 1)} : {...progression, poolSize})} /> : null}
      {"advancePerPool" in progression ? <NumberRow max={Math.min(8, progression.poolSize - 1)} min={1} title={words.advance}
        onChanged={(advancePerPool) => setProgression({...progression, advancePerPool})} value={progression.advancePerPool} /> : null}
      {progression.kind === "turns" ?
        <NumberRow max={60} min={1} onChanged={(turnMinutes) => setProgression({...progression, turnMinutes})} title={words.turnMinutes}
          value={progression.turnMinutes} /> :
        <NumberRow max={180} min={3} onChanged={(matchMinutes) => setProgression({...progression, matchMinutes})} title={words.matchMinutes}
          value={progression.matchMinutes} />}
      <NumberRow max={30} min={0} onChanged={(changeoverMinutes) => setProgression({...progression, changeoverMinutes})} title={words.changeover}
        value={progression.changeoverMinutes} />
      {result.kind === "judged" ? <>
        <NumberRow max={result.maximumMark - 1} min={0} onChanged={(minimumMark) => setResult({...result, minimumMark})} title={words.lowest}
          value={result.minimumMark} />
        <NumberRow max={100} min={result.minimumMark + 1} onChanged={(maximumMark) => setResult({...result, maximumMark})} title={words.highest}
          value={result.maximumMark} />
      </> : null}
    </CatchStack>
    {"thirdPlace" in progression ? <SwitchField onChanged={(thirdPlace) => setProgression({...progression, thirdPlace})} title={words.thirdPlace}
      value={progression.thirdPlace} /> : null}
    {turns ? <SwitchField onChanged={(on) => setResult(on ? {kind: "judged", minimumMark: 1, maximumMark: 10} : {kind: "none"})} title={words.judged}
      value={result.kind === "judged"} /> : null}
  </PlanEditor>;
}

/** The questions this plan put on the form. What the host added in the app stays there. */
export function FormEditor({plan, run}: PartProps) {
  const {form} = copy;
  const [questions, setQuestions] = useState(() => questionDrafts(run.questions));
  const [tried, setTried] = useState(false);
  const change = (): PlanChange | null => {
    setTried(true);
    return questions.every(({label, answers}) => label.trim() && answersOf(answers).length !== 1) ? questionsChange(run, questions) : null;
  };
  const set = (key: string, next: Partial<QuestionDraft>) =>
    setQuestions(questions.map((question) => question.key === key ? {...question, ...next} : question));
  return <PlanEditor change={change} plan={plan} title={form.title}>
    {questions.map((question, index) => {
      const number = {number: index + 1};
      const picks = question.answers.trim() !== "";
      return <CatchStack aria-label={fill(form.question, number)} gap={12} key={question.key} role="group">
        <CatchField errorText={tried && !question.label.trim() ? form.blank : null} maxLength={240} onChanged={(label) => set(question.key, {label})}
          recipe="input" title={fill(form.question, number)} value={question.label} />
        <CatchField errorText={tried && answersOf(question.answers).length === 1 ? form.oneAnswer : null} helperText={form.answersHint} maxLines={10} minLines={3} onChanged={(answers) => set(question.key, {answers})} recipe="input"
          title={form.answers} value={question.answers} />
        {picks ? <SwitchField onChanged={(several) => set(question.key, {several})} title={form.several} value={question.several} /> : null}
        {picks && !question.several ? <SwitchField onChanged={(allowsOther) => set(question.key, {allowsOther})} title={form.allowsOther}
          value={question.allowsOther} /> : null}
        <SwitchField onChanged={(required) => set(question.key, {required})} title={form.required} value={question.required} />
        <CatchStack align="start">
          <CatchButton label={fill(form.remove, number)} onPressed={() => setQuestions(questions.filter(({key}) => key !== question.key))} size="sm"
            variant="secondary" />
        </CatchStack>
      </CatchStack>;
    })}
    {questions.length < 20 ? <CatchStack align="start">
      <CatchButton label={form.add} size="sm" variant="secondary"
        onPressed={() => setQuestions([...questions, newQuestion([...run.questions, ...questions].map(({key}) => key))])} />
    </CatchStack> : null}
    {run.questions.some(({fromPlan}) => !fromPlan) ? <CatchText as="p" tone="secondary" variant="body-small">{form.kept}</CatchText> : null}
  </PlanEditor>;
}

const messageKinds = ["start", "upNext", "results"] as const;

export function MessagesEditor({plan, run}: PartProps) {
  const {messages: words} = copy;
  const [messages, setMessages] = useState(run.messages);
  const [guestPhotos, setGuestPhotos] = useState(run.guestPhotos);
  return <PlanEditor change={() => ({messages, guestPhotos})} plan={plan} title={words.title}>
    {messageKinds.map((kind) => <SwitchField key={kind} onChanged={(on) => setMessages(messageKinds.filter((item) =>
      item === kind ? on : messages.includes(item)))} title={words.kinds[kind]} value={messages.includes(kind)} />)}
    <SwitchField onChanged={setGuestPhotos} title={words.photos} value={guestPhotos} />
  </PlanEditor>;
}
