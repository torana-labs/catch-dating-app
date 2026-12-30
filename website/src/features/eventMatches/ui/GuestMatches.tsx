import {
  CatchButton,
  CatchEmptyState,
  CatchErrorState,
  CatchField,
  CatchForm,
  type CatchFormat,
  CatchIndexRow,
  CatchNotice,
  CatchSection,
  CatchSkeleton,
  CatchStack,
  CatchSurface,
  CatchText,
} from "@catch/web-ui";
import {useState, type ReactNode} from "react";
import {eventBoardCopy, guestMatchesCopy as copy} from "../../../content/eventMatches";
import type {EventBoard} from "../../../shared/firebase/firebase";
import {useGuestMatches, type GuestMatchesController} from "../controllers/useGuestMatches";
import {
  contestName,
  decidesMatch,
  entryName,
  minutesLeft,
  placeName,
  typedScores,
  type Contest,
} from "../model/eventBoard";
import {guestHero, ownContests, scoreTasks, turnsBefore, type ScoreTask} from "../model/guestMatches";
import {FinalPlaces, OfflineNotice, PoolTable, StageOrder} from "./boardRows";

const noop = () => undefined;

/**
 * A guest's matches or stage turn at one event: what they do next, any score
 * waiting for them, and how everyone stands. An event that moves on another
 * way gets `otherwise`.
 */
export function GuestMatches({eventId, uid, ...look}: {eventId: string; uid: string} & Look) {
  return <GuestMatchesView controller={useGuestMatches(eventId, uid)} {...look} />;
}

interface Look {
  format: CatchFormat | null;
  /** What the host is telling everyone right now. */
  note?: string | null;
  otherwise?: ReactNode;
}

export function GuestMatchesView({controller, format, note, otherwise = null}: {controller: GuestMatchesController} & Look) {
  const {board, stage, status, offlineSince} = controller;
  if (stage === null) return <>{otherwise}</>;
  if (status === "loading") return <CatchSkeleton count={3} label={copy.loading} shape="rows" />;
  if (status === "failed") {
    return <CatchErrorState message={copy.failedBody} mode="inline" onRetry={controller.retry} retryLabel={copy.retry}
      title={copy.failedTitle} />;
  }
  if (board === null) {
    const {title, body} = copy.notYet[stage];
    return <CatchSurface block="tile"><CatchEmptyState message={body} title={title} /></CatchSurface>;
  }
  return (
    <>
      <OfflineNotice since={offlineSince} />
      <Hero board={board} controller={controller} format={format} />
      {note ? <CatchNotice body={note} recipe="inline" tone="event" /> : null}
      <Scores board={board} controller={controller} />
      <Teammates controller={controller} />
      <Standings board={board} mine={controller.mine} />
    </>
  );
}

function Hero({board, controller: {mine, now, offlineSince, queue: {sends}}, format}: {
  board: EventBoard; controller: GuestMatchesController; format: CatchFormat | null;
}) {
  const hero = guestHero(board, mine);
  // The score that is waiting says enough by itself.
  if (hero.kind === "nothingNext" && scoreTasks(board, mine, sends, now).length) return null;
  if (hero.kind === "notPlaying") return <CatchText tone="secondary" variant="body-small">{copy.notPlaying}</CatchText>;
  if (hero.kind === "nothingNext") {
    return <CatchSurface block="tile"><CatchEmptyState message={copy.nothingNext.body} title={copy.nothingNext.title} /></CatchSurface>;
  }
  const spotlight = (kicker: string, title: string, body: string, trailing: string | null = null) => (
    <CatchSurface block="spotlight" color={format ?? "ink"}>
      <CatchStack gap={8}>
        <CatchStack direction="row" gap={12} justify="between">
          <CatchText variant="label-kicker">{kicker}</CatchText>
          {trailing ? <CatchText numeric variant="label-kicker">{trailing}</CatchText> : null}
        </CatchStack>
        <CatchText as="h2" variant="display-lg">{title}</CatchText>
        <CatchText variant="body">{body}</CatchText>
      </CatchStack>
    </CatchSurface>
  );
  if (hero.kind === "place") {
    const mark = board.contests.find(({stage, sides}) => stage === "turn" && sides[0]?.entryId === hero.entryId)?.scores?.[0];
    const name = entryName(board, hero.entryId);
    return spotlight(copy.finalPlace, copy.placeOf(hero.place, board.entries.length), mark == null ? name : copy.withMark(name, mark));
  }
  const {contest} = hero;
  const name = contestName(board, contest);
  const turn = contest.stage === "turn";
  if (hero.kind === "turnDone") return spotlight(name, copy.turnDone, copy.turnDoneBody);
  if (hero.kind === "onNow") {
    // Without a connection nobody can say whether it is still on.
    const left = offlineSince === null ? minutesLeft(board, contest, now) : null;
    return spotlight(eventBoardCopy.onNow, turn ? copy.onStageNow : placeName(board, contest) ?? eventBoardCopy.onNow, name,
      left === null ? null : eventBoardCopy.minutesLeft(left));
  }
  const at = eventBoardCopy.time(contest.startsAtMillis ?? 0);
  return turn ? spotlight(copy.nextTurn, at, copy.before(turnsBefore(board, contest))) :
    spotlight(copy.nextMatch, copy.courtAt(placeName(board, contest), at), name);
}

function Scores({board, controller}: {board: EventBoard; controller: GuestMatchesController}) {
  const {queue, mine, now} = controller;
  // Until something is typed, a match that is on asks for its score by itself.
  const [editing, setEditing] = useState<string | null>(null);
  const tasks = scoreTasks(board, mine, queue.sends, now);
  const send = (contest: Contest, scores: number[]) => {
    setEditing(null);
    queue.send({kind: "score", payload: {eventId: controller.eventId, contestId: contest.id,
      sideEntryIds: contest.sides.flatMap(({entryId}) => entryId ?? []), scores}});
  };
  return (
    <>
      {queue.problem ? <CatchNotice body={queue.problem} recipe="inline" tone="danger" /> : null}
      {tasks.map((task) => (
        <ScoreTaskCard board={board} busy={queue.busy} editing={task.kind === "enter" || editing === task.contest.id} key={task.contest.id}
          onEdit={(open) => setEditing(open ? task.contest.id : null)} onSend={(scores) => send(task.contest, scores)} task={task} />
      ))}
    </>
  );
}

function ScoreTaskCard({board, task, editing, busy, onEdit, onSend}: {
  board: EventBoard; task: ScoreTask; editing: boolean; busy: boolean;
  onEdit: (open: boolean) => void; onSend: (scores: number[]) => void;
}) {
  const {contest, kind, own, theirs} = task;
  const names = contest.sides.map(({entryId}) => entryName(board, entryId ?? ""));
  const other = names[1 - task.side]!;
  const score = eventBoardCopy.score;
  if (editing) {
    return <ScoreForm board={board} names={names} note={copy.enterNote(other)} onCancel={kind === "enter" ? null : () => onEdit(false)}
      onSend={onSend} start={own ?? theirs} />;
  }
  const change = <CatchStack align="start">
    <CatchButton label={copy.change} onPressed={() => onEdit(true)} size="sm" variant="secondary" />
  </CatchStack>;
  if (kind === "confirm") {
    return (
      <CatchStack gap={12}>
        <CatchSection note={copy.confirmNote(other)} title={copy.confirmTitle}>
          {names.map((name, index) => <CatchIndexRow density="compact" key={contest.sides[index]!.entryId} title={name}
            value={theirs?.[index]} wrap />)}
        </CatchSection>
        <CatchStack direction="row" equal gap={8}>
          <CatchButton fullWidth label={copy.wrong} onPressed={() => onEdit(true)} variant="secondary" />
          <CatchButton fullWidth label={copy.confirm} onPressed={() => onSend(theirs!)} status={busy ? "loading" : "idle"} />
        </CatchStack>
      </CatchStack>
    );
  }
  const [title, body] = kind === "unsent" ? [copy.unsentTitle, copy.unsentBody(score(own!))] :
    kind === "disputed" ? [copy.disputedTitle, copy.disputedBody(score(own!), score(theirs!))] :
      [copy.waitingTitle(other), copy.youSent(score(own!))];
  return (
    <CatchSurface block="tile">
      <CatchStack gap={12}>
        <CatchStack gap={4}>
          <CatchText as="h2" variant="title-bar">{title}</CatchText>
          <CatchText tone="secondary" variant="body-small">{eventBoardCopy.versus(names[0]!, names[1]!)}</CatchText>
          <CatchText role="status" variant="body">{body}</CatchText>
        </CatchStack>
        {change}
      </CatchStack>
    </CatchSurface>
  );
}

function ScoreForm({board, names, note, start, onSend, onCancel}: {
  board: EventBoard; names: string[]; note: string; start: number[] | null;
  onSend: (scores: number[]) => void; onCancel: (() => void) | null;
}) {
  const [typed, setTyped] = useState(() => [0, 1].map((side) => start ? String(start[side]) : ""));
  const [problem, setProblem] = useState("");
  const submit = () => {
    const scores = typedScores(typed);
    if (!scores) return setProblem(copy.bothScores);
    if (!decidesMatch(board, scores)) return setProblem(copy.needsWinner);
    onSend(scores);
  };
  return (
    <CatchSurface block="tile">
      <CatchForm aria-label={copy.enterTitle} data-fields="boxed" noValidate onSubmit={(event) => { event.preventDefault(); submit(); }}>
        <CatchStack gap={12}>
          <CatchText as="h2" variant="title-bar">{copy.enterTitle}</CatchText>
          {names.map((name, side) => (
            <CatchField errorText={side === 1 ? problem || null : null} key={side} keyboardType="number" maxLength={4}
              onChanged={(value) => { setProblem(""); setTyped((now) => now.map((old, index) => index === side ? value : old)); }}
              recipe="input" title={name} value={typed[side]} />
          ))}
          <CatchText tone="secondary" variant="body-small">{note}</CatchText>
          <CatchStack direction="row" gap={8} wrap>
            <CatchButton label={copy.send} onPressed={noop} type="submit" />
            {onCancel ? <CatchButton label={copy.cancel} onPressed={onCancel} variant="quiet" /> : null}
          </CatchStack>
        </CatchStack>
      </CatchForm>
    </CatchSurface>
  );
}

/** Who a guest plays with. Someone who plays alone is already named above. */
function Teammates({controller: {playing}}: {controller: GuestMatchesController}) {
  return <>{playing?.filter(({memberNames}) => memberNames.length > 1).map((team) => (
    <CatchSection key={team.entryId} title={team.name}>
      {team.memberNames.map((name, index) => <CatchIndexRow density="compact" key={`${name}-${index}`} title={name} wrap />)}
    </CatchSection>
  ))}</>;
}

function Standings({board, mine}: {board: EventBoard; mine: ReadonlySet<string>}) {
  const own = ownContests(board, mine);
  const matches = own.filter(({stage}) => stage !== "turn").sort((a, b) => a.order - b.order);
  const pools = [...new Set(own.flatMap(({poolIndex}) => poolIndex ?? []))];
  return (
    <>
      {matches.length ? (
        <CatchSection title={copy.yourMatches}>
          {matches.map((contest) => <CatchIndexRow density="compact" key={contest.id}
            subtitle={placeName(board, contest) ?? undefined} title={contestName(board, contest)} value={matchStatus(contest)} wrap />)}
        </CatchSection>
      ) : null}
      {pools.map((index) => <PoolTable board={board} index={index} key={index} mine={mine} />)}
      {board.placings.length ? <FinalPlaces board={board} mine={mine} /> :
        board.progression.kind === "turns" ? <StageOrder board={board} mine={mine} /> : null}
    </>
  );
}

function matchStatus(contest: Contest): string {
  if (contest.scores) return eventBoardCopy.score(contest.scores);
  switch (contest.status) {
    case "called": return eventBoardCopy.onNow;
    case "scheduled": return contest.startsAtMillis === null ? "" : eventBoardCopy.time(contest.startsAtMillis);
    case "reported":
    case "disputed": return copy.notAgreed;
    case "walkover":
    case "cancelled": return eventBoardCopy.noShow;
    default: return "";
  }
}
