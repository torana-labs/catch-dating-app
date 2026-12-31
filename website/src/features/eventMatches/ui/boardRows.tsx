import {CatchButton, CatchIndexRow, CatchNotice, CatchSection, CatchStack} from "@catch/web-ui";
import {useState, type ReactNode} from "react";
import {eventBoardCopy as copy, guestMatchesCopy} from "../../../content/eventMatches";
import type {EventBoard} from "../../../shared/firebase/firebase";
import {entryName, finalPlaces, type Contest} from "../model/eventBoard";

const nobody: ReadonlySet<string> = new Set();

/** What a list says at the end of one turn's row: its time, that it is on, or that it is over. */
export function turnStatus(contest: Contest): string {
  switch (contest.status) {
    case "called": return copy.onStage;
    case "scheduled": return contest.startsAtMillis === null ? "" : copy.time(contest.startsAtMillis);
    case "cancelled": return copy.noShow;
    default: return copy.done;
  }
}

export function OfflineNotice({since}: {since: number | null}) {
  return since === null ? null : <CatchNotice body={copy.offlineSince(since)} recipe="inline" tone="warning" />;
}

/** A list that opens on its most useful rows and can show them all. */
function LongSection({title, rows, first}: {title: string; rows: ReactNode[]; first: number[]}) {
  const [all, setAll] = useState(false);
  const shown = all || first.length >= rows.length ? rows : first.map((index) => rows[index]);
  return (
    <CatchStack gap={8}>
      <CatchSection title={title}>{shown}</CatchSection>
      {shown.length < rows.length ? (
        <CatchStack align="start">
          <CatchButton label={guestMatchesCopy.showAll(rows.length)} onPressed={() => setAll(true)} size="sm" variant="quiet" />
        </CatchStack>
      ) : null}
    </CatchStack>
  );
}

/** The stage order from the turn before the one that is on. */
export function StageOrder({board, mine = nobody}: {board: EventBoard; mine?: ReadonlySet<string>}) {
  const turns = board.contests.filter(({stage}) => stage === "turn").sort((a, b) => a.order - b.order);
  const next = turns.findIndex(({status}) => status === "called" || status === "scheduled");
  const start = Math.max(0, Math.min(next < 0 ? turns.length : next - 1, turns.length - 8));
  const isMine = (contest: Contest) => mine.has(contest.sides[0]?.entryId ?? "");
  const first = turns.flatMap((turn, index) => (index >= start && index < start + 8) || isMine(turn) ? [index] : []);
  return <LongSection first={first} rows={turns.map((turn, index) => (
    <CatchIndexRow density="compact" key={turn.id} rank={index + 1} selected={isMine(turn)}
      title={entryName(board, turn.sides[0]?.entryId ?? "")} value={turnStatus(turn)} wrap />
  ))} title={copy.stageOrder} />;
}

export function FinalPlaces({board, mine = nobody}: {board: EventBoard; mine?: ReadonlySet<string>}) {
  const places = finalPlaces(board);
  if (!places.length) return null;
  return <LongSection first={places.flatMap((row, index) => index < 8 || mine.has(row.entryId) ? [index] : [])}
    rows={places.map((row) => (
      <CatchIndexRow density="compact" key={row.entryId} rank={row.place} selected={mine.has(row.entryId)}
        title={row.name} value={row.mark ?? undefined} wrap />
    ))} title={copy.finalPlaces} />;
}

export function PoolTable({board, index, mine = nobody}: {board: EventBoard; index: number; mine?: ReadonlySet<string>}) {
  const {progression} = board;
  const rows = [...board.pools[index]?.rows ?? []].sort((a, b) => a.place - b.place);
  return (
    <CatchSection note={"advancePerPool" in progression ? copy.advance(progression.advancePerPool) : undefined} title={copy.pool(index)}>
      {rows.map((row) => (
        <CatchIndexRow density="compact" key={row.entryId} rank={row.place} selected={mine.has(row.entryId)}
          subtitle={guestMatchesCopy.record(row.played, row.won)} title={entryName(board, row.entryId)}
          value={guestMatchesCopy.points(row.points)} wrap />
      ))}
    </CatchSection>
  );
}
