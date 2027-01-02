import {
  CatchEmptyState,
  CatchErrorState,
  CatchNotice,
  CatchPageBody,
  CatchRoot,
  CatchSkeleton,
  CatchStack,
  CatchSurface,
  CatchText,
  CatchViewport,
} from "@catch/web-ui";
import type {ReactNode} from "react";
import {useParams} from "react-router";
import {eventBoardCopy, eventScreenCopy as copy, guestMatchesCopy} from "../../../content/eventMatches";
import type {EventBoard} from "../../../shared/firebase/firebase";
import {WebsitePageMain} from "../../../shared/site";
import {useEventScreen, type EventScreenController} from "../controllers/useEventScreen";
import {
  contestName,
  contestsOnNow,
  contestStageOf,
  contestsUpNext,
  entryName,
  finalPlaces,
  isOver,
  knockoutRounds,
  minutesLeft,
  placeName,
  sideName,
  type Contest,
} from "../model/eventBoard";
import {pageOf, screenSide, type ScreenSide} from "../model/eventScreen";
import {turnStatus} from "./boardRows";

/** The event's big screen, opened from the host's private link. Nobody taps it, so it never asks anything. */
export function EventScreenPage() {
  const {eventId = "", token = ""} = useParams<{eventId: string; token: string}>();
  return <EventScreenView controller={useEventScreen(eventId, token)} />;
}

export function EventScreenView({controller}: {controller: EventScreenController}) {
  const {screen, status, now, offlineSince} = controller;
  return (
    <CatchRoot theme="night">
      <CatchViewport><WebsitePageMain id="event-screen">
        <CatchPageBody pb="s8" pt="s8">
          {status === "loading" ? <CatchSkeleton count={6} label={copy.loading} shape="rows" /> :
            status === "gone" ? <CatchEmptyState icon="link" message={copy.goneBody} title={copy.goneTitle} /> :
              status === "failed" || !screen ? <CatchErrorState message={copy.failedBody} title={copy.failedTitle} /> : (
                <CatchStack gap={40}>
                  <CatchStack align="center" direction="row" gap={24} justify="between">
                    <CatchText as="h1" variant="page-title">{screen.title}</CatchText>
                    <CatchText numeric variant="display-title">{eventBoardCopy.time(now)}</CatchText>
                  </CatchStack>
                  {offlineSince === null ? null :
                    <CatchNotice body={copy.offline(eventBoardCopy.time(offlineSince))} recipe="inline" tone="warning" />}
                  {screen.board ? <Board board={screen.board} now={now} offline={offlineSince !== null} /> : <Soon />}
                </CatchStack>
              )}
        </CatchPageBody>
      </WebsitePageMain></CatchViewport>
    </CatchRoot>
  );
}

function Soon() {
  return <CatchEmptyState icon="time" message={copy.soon.body} title={copy.soon.title} />;
}

function Board({board, now, offline}: {board: EventBoard; now: number; offline: boolean}) {
  return (
    <CatchStack collapseBelow="expanded" direction="row" gap={48} railSide="start" railWidth="wide">
      <CatchStack gap={40}>
        <OnNow board={board} now={now} offline={offline} />
        <UpNext board={board} />
      </CatchStack>
      <Side board={board} side={screenSide(board, now)} />
    </CatchStack>
  );
}

function Column({title, children}: {title: string; children: ReactNode}) {
  return <CatchStack as="section" gap={16}><CatchText as="h2" variant="display-title">{title}</CatchText>{children}</CatchStack>;
}

function OnNow({board, now, offline}: {board: EventBoard; now: number; offline: boolean}) {
  const contests = contestsOnNow(board);
  const turns = contestStageOf(board.progression.kind) === "turn";
  return (
    <Column title={turns ? eventBoardCopy.onStage : eventBoardCopy.onNow}>
      {contests.length === 0 ? (
        <CatchText tone="secondary" variant="body-lead">
          {board.contests.every((contest) => isOver(contest) || contest.status === "reported") ? copy.allDone :
            turns ? copy.betweenTurns : copy.betweenMatches}
        </CatchText>
      ) : pageOf(contests, 4, now).map((contest) => {
        const left = offline ? null : minutesLeft(board, contest, now);
        return (
          <CatchSurface block="spotlight" color="ink" key={contest.id}>
            <CatchStack gap={8}>
              <CatchStack direction="row" gap={12} justify="between">
                <CatchText variant="body-lead">{placeName(board, contest) ?? eventBoardCopy.onNow}</CatchText>
                <CatchText numeric variant="body-lead">{left !== null ? eventBoardCopy.minutesLeft(left) :
                  contest.startsAtMillis === null ? "" : copy.startedAt(eventBoardCopy.time(contest.startsAtMillis))}</CatchText>
              </CatchStack>
              <CatchText variant="display-title">{contestName(board, contest)}</CatchText>
            </CatchStack>
          </CatchSurface>
        );
      })}
    </Column>
  );
}

function UpNext({board}: {board: EventBoard}) {
  const next = contestsUpNext(board).slice(0, 4);
  if (!next.length) return null;
  return (
    <Column title={eventBoardCopy.upNext}>
      {next.map((contest) => (
        <Line key={contest.id} name={contestName(board, contest)} under={roundName(board, contest)}
          value={contest.startsAtMillis === null ? "" : eventBoardCopy.time(contest.startsAtMillis)} />
      ))}
    </Column>
  );
}

function roundName(board: EventBoard, contest: Contest): string | null {
  const round = contest.stage !== "knockout" ? null : knockoutRounds(board).thirdPlace?.id === contest.id ? eventBoardCopy.thirdPlace :
    knockoutRounds(board).rounds.find(({contests}) => contests.includes(contest))?.name ?? null;
  return contest.stage === "turn" ? null : [round, placeName(board, contest)].filter(Boolean).join(", ");
}

function Line({name, value, under = null, strong = true}: {name: string; value: string | number; under?: string | null; strong?: boolean}) {
  return (
    <CatchStack direction="row" gap={16} justify="between">
      <CatchStack gap={2}>
        <CatchText maxLines={1} tone={strong ? "primary" : "secondary"} variant="display-sm">{name}</CatchText>
        {under ? <CatchText tone="secondary" variant="body-lead">{under}</CatchText> : null}
      </CatchStack>
      <CatchText numeric tone={strong ? "primary" : "secondary"} variant="display-sm">{value}</CatchText>
    </CatchStack>
  );
}

function Side({board, side}: {board: EventBoard; side: ScreenSide}) {
  switch (side.kind) {
    case "places": return (
      <Column title={eventBoardCopy.finalPlaces}>
        <CatchSurface block="tile" padding="lg"><CatchStack gap={16}>
          {finalPlaces(board).slice(0, 12).map(({entryId, place, name}) =>
            <Line key={entryId} name={name} strong={place <= 3} value={eventBoardCopy.ordinal(place)} />)}
        </CatchStack></CatchSurface>
      </Column>
    );
    case "turns": return (
      <Column title={eventBoardCopy.stageOrder}>
        <CatchSurface block="tile" padding="lg"><CatchStack gap={16}>
          {side.turns.map(({contest, position}) => <Line key={contest.id} name={`${position}. ${contestName(board, contest)}`}
            strong={contest.status === "called" || contest.status === "scheduled"} value={turnStatus(contest)} />)}
        </CatchStack></CatchSurface>
      </Column>
    );
    case "pools": return (
      <CatchStack columns={2} gap={24}>
        {side.pools.map((index) => (
          <Column key={index} title={eventBoardCopy.pool(index)}>
            <CatchSurface block="tile" padding="lg"><CatchStack gap={16}>
              {[...board.pools[index]!.rows].sort((a, b) => a.place - b.place).map(({entryId, place, points}) => (
                <Line key={entryId} name={entryName(board, entryId)} value={guestMatchesCopy.points(points)}
                  strong={"advancePerPool" in board.progression ? place <= board.progression.advancePerPool : true} />
              ))}
            </CatchStack></CatchSurface>
          </Column>
        ))}
      </CatchStack>
    );
    // A phone has no room for the rounds side by side: they follow each other.
    case "bracket": return (
      <CatchStack collapseBelow="medium" direction="row" equal gap={24}>
        {side.rounds.map(({name, contests}) => (
          <CatchStack gap={16} key={name}>
            <CatchText as="h2" variant="display-title">{name}</CatchText>
            {contests.map((contest) => <BracketMatch board={board} contest={contest} key={contest.id} />)}
          </CatchStack>
        ))}
      </CatchStack>
    );
  }
}

function BracketMatch({board, contest}: {board: EventBoard; contest: Contest}) {
  const on = contest.status === "called";
  const place = placeName(board, contest);
  const third = contest.sides.some(({takes}) => takes === "loser");
  const label = [third ? eventBoardCopy.thirdPlace : null, on ? copy.onNowAt(place) : place].filter(Boolean).join(", ");
  return (
    <CatchSurface block="tile">
      <CatchStack gap={6}>
        <CatchText tone={on ? "success" : "secondary"} variant="body-lead">{label}</CatchText>
        {contest.sides.map((side, index) => <Line key={index} name={sideName(board, side)} value={contest.scores?.[index] ?? ""}
          strong={side.entryId !== null && (contest.winnerEntryId === null || contest.winnerEntryId === side.entryId)} />)}
      </CatchStack>
    </CatchSurface>
  );
}
