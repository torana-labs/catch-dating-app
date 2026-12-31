import {CatchIndexRow, CatchMetricTile, CatchPageBody, CatchPaneLayout, CatchRoot, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {weddingSampleCopy, weddingSampleWorld as world} from "@content/weddingsSample";
import {programmeTime} from "../../programmes/model/programmeLinkModel";
import type {PlannerBoard, PlannerCar} from "../model/weddingSampleModel";

const copy = weddingSampleCopy.planner;
const time = (millis: number) => programmeTime(millis, world.timezone);
const sentence = (names: string) => `${names.charAt(0).toUpperCase()}${names.slice(1)}`;

function carStatus(car: PlannerCar): {status: string; tone: "success" | "secondary" | "warning"} {
  if (car.state === "arrived") return {status: copy.carArrived(time(car.arrived)), tone: "success"};
  if (car.state === "enRoute") return {status: copy.carLeft(time(car.left)), tone: "secondary"};
  return {status: copy.carWaiting, tone: "warning"};
}

/** The planner's Friday, drawn for the sample: what needs them, the cars, and who lands when. */
export function WeddingSamplePlannerBoard({board, giveRoom, acceptId}: {
  board: PlannerBoard;
  giveRoom: (partyId: string) => void;
  acceptId: (guestId: string) => void;
}) {
  return (
    <CatchRoot format="dinner" theme="day">
      <CatchPageBody gutter={false} pb="s4" pt="s4">
        <CatchPaneLayout pattern="wide-table" main={
          <CatchStack gap="section">
            <CatchStack gap={4}>
              <CatchText tone="secondary" variant="label-kicker">{copy.kicker}</CatchText>
              <CatchText as="h2" variant="page-title">{copy.title}</CatchText>
            </CatchStack>
            <CatchStack collapseBelow="medium" direction="row" equal gap={12}>
              <CatchMetricTile label={copy.landing} value={board.counts.landing} />
              <CatchMetricTile label={copy.inTheAir} value={board.counts.inTheAir} />
              <CatchMetricTile label={copy.onTheWay} value={board.counts.onTheWay} />
              <CatchMetricTile label={copy.atHotel} value={board.counts.atHotel} />
            </CatchStack>
            <CatchSection container="tile" empty={copy.nothing} title={copy.needsYou}>
              {[
                ...board.late.map((party) => (
                  <CatchIndexRow density="regular" icon="arrivals" key={`late-${party.id}`} subtitle={copy.lateBody(party.lateMinutes)}
                    title={copy.late(party.flight, time(party.lands))} wrap />
                )),
                ...board.noRoom.map((party) => (
                  <CatchIndexRow action={{label: copy.giveRoom(world.spareRoom), onPressed: () => giveRoom(party.id), variant: "primary"}} density="regular"
                    icon="hotel" key={`room-${party.id}`} subtitle={copy.noRoomBody(world.hotel.name, world.spareRoom)} title={copy.noRoom(party.names)} wrap />
                )),
                ...board.idsToCheck.map((guest) => (
                  <CatchIndexRow action={{label: copy.accept, onPressed: () => acceptId(guest.guestId)}} density="regular" icon="protected"
                    key={`id-${guest.guestId}`} subtitle={copy.checkIdBody} title={copy.checkId(guest.name)} wrap />
                )),
              ]}
            </CatchSection>
            <CatchSection title={copy.cars}>
              {board.cars.map((car) => {
                const {status, tone} = carStatus(car);
                return <CatchIndexRow density="compact" icon="route" key={car.id} status={status} statusTone={tone}
                  subtitle={copy.carLine(car.people, car.names)} title={copy.car(car.vehicle, car.plate)} wrap />;
              })}
            </CatchSection>
            <CatchSection title={copy.arrivals}>
              {board.parties.map((party) => (
                <CatchIndexRow density="compact" key={party.id} meta={party.room ? copy.room(party.room) : copy.roomNeeded}
                  status={party.landed ? copy.landed(time(party.lands)) : copy.lands(time(party.lands))}
                  statusTone={party.landed ? "success" : party.lateMinutes > 0 ? "warning" : "secondary"}
                  subtitle={copy.from(party.flight, party.city)} title={sentence(party.names)} value={String(party.people)} wrap />
              ))}
            </CatchSection>
            <CatchSection title={copy.replies}>
              <CatchIndexRow density="compact" icon="people" subtitle={copy.household} title={copy.repliedHaldi(board.haldiComing)} wrap />
            </CatchSection>
          </CatchStack>
        } />
      </CatchPageBody>
    </CatchRoot>
  );
}
