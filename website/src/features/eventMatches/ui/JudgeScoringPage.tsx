import {
  CatchButton,
  CatchChip,
  CatchEmptyState,
  CatchErrorState,
  CatchField,
  CatchForm,
  CatchIndexRow,
  CatchNotice,
  CatchPageBody,
  CatchPaneLayout,
  CatchRoot,
  CatchSection,
  CatchSkeleton,
  CatchStack,
  CatchSurface,
  CatchText,
  CatchTopBar,
  CatchViewport,
} from "@catch/web-ui";
import {publicSiteCopy} from "@content/site";
import {useState, type ReactNode} from "react";
import {useParams} from "react-router";
import {eventBoardCopy, judgeCopy as copy} from "../../../content/eventMatches";
import type {EventBoard} from "../../../shared/firebase/firebase";
import {WebsitePageMain} from "../../../shared/site";
import {SignInButton} from "../../account/ui/SignInSheet";
import {useJudgeScoring, type JudgeScoringController} from "../controllers/useJudgeScoring";
import {contestsUpNext, entryName, minutesLeft} from "../model/eventBoard";
import {markChoices, typedMark, type JudgedTurn, type JudgeSheet} from "../model/judging";
import {OfflineNotice} from "./boardRows";

const noop = () => undefined;

/** A judge's page, opened from the host's link: who is on stage, one mark, one note and the marks so far. */
export function JudgeScoringPage() {
  const {eventId = ""} = useParams<{eventId: string}>();
  return <JudgeScoringView controller={useJudgeScoring(eventId)} />;
}

export function JudgeScoringView({controller}: {controller: JudgeScoringController}) {
  return (
    <CatchRoot theme="night">
      <CatchViewport topBar={<CatchTopBar homeHref="/" title={publicSiteCopy.wordmark} variant="site" />}>
        <WebsitePageMain id="event-judging">
          <CatchPageBody gutter={false} pb="s8" pt="s4">
            <CatchPaneLayout main={<CatchStack gap={20}><Stage controller={controller} /></CatchStack>} pattern="reading" />
          </CatchPageBody>
        </WebsitePageMain>
      </CatchViewport>
    </CatchRoot>
  );
}

function Head({title, body, children}: {title: string; body: string; children?: ReactNode}) {
  return (
    <CatchStack gap={16}>
      <CatchStack gap={8}>
        <CatchText as="h1" variant="page-title">{title}</CatchText>
        <CatchText tone="secondary" variant="body">{body}</CatchText>
      </CatchStack>
      {children ? <CatchStack direction="row" gap={8} wrap>{children}</CatchStack> : null}
    </CatchStack>
  );
}

function Stage({controller: c}: {controller: JudgeScoringController}) {
  switch (c.phase) {
    case "loading": return <CatchSkeleton count={4} label={copy.loading} shape="rows" />;
    case "signedOut": return <Head body={copy.signInBody} title={copy.signInTitle}>
      <SignInButton label={copy.signIn} size="md" variant="primary" />
    </Head>;
    case "notJudge": return <Head body={copy.notJudgeBody(c.phone)} title={copy.notJudgeTitle}>
      <CatchButton label={copy.checkAgain} onPressed={c.retry} />
      <CatchButton label={copy.changeAccount} onPressed={c.changeAccount} variant="quiet" />
    </Head>;
    case "failed": return <CatchErrorState message={copy.failedBody} onRetry={c.retry} retryLabel={copy.retry} title={copy.failedTitle} />;
    case "noTurns": return <Head body={copy.noTurnsBody} title={copy.noTurnsTitle} />;
    case "notJudged": return <Head body={copy.notJudgedBody} title={copy.notJudgedTitle} />;
    case "ready": return <Sheet board={c.board!} controller={c} sheet={c.sheet!} />;
  }
}

function Sheet({controller, board, sheet}: {controller: JudgeScoringController; board: EventBoard; sheet: JudgeSheet}) {
  // Whoever a judge has begun to mark stays open when the next one goes on stage.
  const [picked, setPicked] = useState<string | null>(null);
  const {now, offlineSince} = controller;
  const open = sheet.begun.find(({entryId}) => entryId === picked) ?? sheet.onStage;
  const editing = open !== null && !sheet.revealed && (picked === open.entryId || open.mark === null);
  return (
    <>
      <OfflineNotice since={offlineSince} />
      {sheet.revealed ? <CatchNotice body={copy.revealedBody} recipe="inline" title={copy.revealedTitle} tone="success" /> : null}
      {controller.problem ? <CatchNotice body={controller.problem} recipe="inline" tone="danger" /> : null}
      {open && !sheet.revealed ? (
        <OnStage board={board} left={offlineSince === null ? minutesLeft(board, open.contest, now) : null} turn={open} />
      ) : sheet.revealed ? null : <Nobody board={board} sheet={sheet} />}
      {open && editing ? (
        <MarkForm busy={controller.busy} key={open.entryId} onBegin={() => setPicked(open.entryId)}
          onSave={(mark, note) => { setPicked(null); controller.save(open.entryId, mark, note); }}
          range={sheet.range} turn={open} />
      ) : open && open.mark !== null && !sheet.revealed ? (
        <CatchStack align="start" gap={12}>
          <CatchText role="status" variant="body">{open.unsent ? copy.unsent(open.mark) : copy.saved(open.mark)}</CatchText>
          <CatchButton label={copy.change} onPressed={() => setPicked(open.entryId)} size="sm" variant="secondary" />
        </CatchStack>
      ) : null}
      {picked && sheet.onStage && picked !== sheet.onStage.entryId ? (
        <CatchStack align="start"><CatchButton label={copy.back} onPressed={() => setPicked(null)} size="sm" variant="quiet" /></CatchStack>
      ) : null}
      <Marked board={board} onPick={sheet.revealed ? null : setPicked} turns={sheet.begun.filter((turn) => turn !== open || sheet.revealed)} />
      <UpNext board={board} />
    </>
  );
}

function OnStage({board, turn, left}: {board: EventBoard; turn: JudgedTurn; left: number | null}) {
  return (
    <CatchSurface block="spotlight" color="ink">
      <CatchStack gap={8}>
        <CatchText variant="label-kicker">{turn.contest.status === "called" ? copy.onStageNow : copy.earlier}</CatchText>
        <CatchText as="h1" variant="display-lg">{entryName(board, turn.entryId)}</CatchText>
        {left === null ? null : <CatchText numeric variant="body">{eventBoardCopy.minutesLeft(left)}</CatchText>}
      </CatchStack>
    </CatchSurface>
  );
}

function Nobody({board, sheet}: {board: EventBoard; sheet: JudgeSheet}) {
  const {next} = sheet;
  const at = next?.startsAtMillis;
  return (
    <CatchSurface block="tile">
      <CatchEmptyState message={next && !sheet.begun.length ? copy.emptyBody(entryName(board, next.sides[0]?.entryId ?? ""),
        at == null ? null : eventBoardCopy.time(at)) : undefined} title={sheet.begun.length ? copy.betweenTitle : copy.emptyTitle} />
    </CatchSurface>
  );
}

function MarkForm({turn, range, busy, onBegin, onSave}: {
  turn: JudgedTurn; range: JudgeSheet["range"]; busy: boolean; onBegin: () => void; onSave: (mark: number, note: string) => void;
}) {
  const [typed, setTyped] = useState(turn.mark === null ? "" : String(turn.mark));
  const [note, setNote] = useState(turn.note ?? "");
  const [problem, setProblem] = useState(false);
  const choices = markChoices(range);
  const mark = typedMark(typed, range);
  const choose = (value: string) => { onBegin(); setProblem(false); setTyped(value); };
  return (
    <CatchForm aria-label={copy.yourMark} data-fields="boxed" noValidate onSubmit={(event) => {
      event.preventDefault();
      if (mark === null) setProblem(true); else onSave(mark, note);
    }}>
      <CatchStack gap={16}>
        {choices ? (
          <CatchStack gap={8}>
            <CatchStack direction="row" gap={12} justify="between">
              <CatchText as="h2" variant="title-bar">{copy.yourMark}</CatchText>
              <CatchText tone="secondary" variant="body-small">{copy.markRange(range.minimum, range.maximum)}</CatchText>
            </CatchStack>
            <CatchStack aria-label={copy.yourMark} direction="row" gap={8} role="radiogroup" wrap>
              {choices.map((choice) => <CatchChip key={choice} kind="choice" label={String(choice)} onPressed={() => choose(String(choice))}
                selected={mark === choice} />)}
            </CatchStack>
            {problem ? <CatchText role="alert" tone="danger" variant="body-small">{copy.markHint(range.minimum, range.maximum)}</CatchText> : null}
          </CatchStack>
        ) : (
          <CatchField errorText={problem ? copy.markHint(range.minimum, range.maximum) : null} helperText={copy.markRange(range.minimum, range.maximum)}
            keyboardType="number" maxLength={3} onChanged={choose} recipe="input" title={copy.yourMark} value={typed} />
        )}
        <CatchField maxLength={1000} maxLines={3} onChanged={(value) => { onBegin(); setNote(value); }} recipe="input" title={copy.note} value={note} />
        <CatchText tone="secondary" variant="body-small">{copy.privacy}</CatchText>
        <CatchButton fill label={copy.save} onPressed={noop} status={busy ? "loading" : "idle"} type="submit" />
      </CatchStack>
    </CatchForm>
  );
}

function Marked({board, turns, onPick}: {board: EventBoard; turns: JudgedTurn[]; onPick: ((entryId: string) => void) | null}) {
  if (!turns.length) return null;
  return (
    <CatchSection title={copy.alreadyOn}>
      {turns.map(({entryId, mark}) => <CatchIndexRow chevron={onPick !== null} density="compact" key={entryId}
        onTap={onPick ? () => onPick(entryId) : null} title={entryName(board, entryId)} value={mark ?? (onPick ? copy.addMark : "")} wrap />)}
    </CatchSection>
  );
}

function UpNext({board}: {board: EventBoard}) {
  const next = contestsUpNext(board).slice(0, 3);
  if (!next.length) return null;
  return (
    <CatchSection title={eventBoardCopy.upNext}>
      {next.map((turn) => <CatchIndexRow density="compact" key={turn.id} title={entryName(board, turn.sides[0]?.entryId ?? "")}
        value={turn.startsAtMillis === null ? "" : eventBoardCopy.time(turn.startsAtMillis)} wrap />)}
    </CatchSection>
  );
}
