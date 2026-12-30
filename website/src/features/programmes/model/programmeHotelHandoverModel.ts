import type {ProgramHotelHandoverCallableResponse} from "../../../shared/firebase/firebase";
import {programmeHotelHandoverCopy as copy} from "../../../content/programmes";
import {programmeDayTime, programmeTime} from "./programmeLinkModel";

export type HotelHandoverView = ProgramHotelHandoverCallableResponse;
export type HandoverRoom = HotelHandoverView["rooms"][number];
type HandoverGuest = HandoverRoom["guests"][number];
type IncomingCar = NonNullable<HotelHandoverView["incomingCars"]>[number];

export interface IncomingCarRow {
  key: string;
  title: string;
  subtitle: string;
  meta: string;
  left: string;
}

/** The rooms a car's guests are going to, each once, then who has no room yet. */
function carRooms(car: IncomingCar): string[] {
  const rooms = [...new Set(car.passengers.flatMap((passenger) => passenger.roomLabel ?? []))];
  const unplaced = car.passengers.filter((passenger) => passenger.roomLabel === null).map((passenger) => passenger.displayName);
  return [
    ...(rooms.length > 0 ? [copy.carRooms(rooms)] : []),
    ...(unplaced.length > 0 ? [rooms.length > 0 ? copy.carNoRoomFor(unplaced) : copy.carNoRoom] : []),
  ];
}

/** One row per car on its way: who is in it, their rooms, the car itself and when it left. */
export function incomingCarRows(cars: readonly IncomingCar[], timeZone?: string): IncomingCarRow[] {
  return cars.map((car) => {
    const people = copy.people(car.passengerCount);
    const names = car.passengers.map((passenger) => passenger.displayName).join(", ");
    return {
      key: car.tripId,
      title: names || people,
      subtitle: [...carRooms(car), ...(names ? [people] : [])].join(" · "),
      meta: [car.plateDisplay, car.vehicleLabel, car.pickupLabel && copy.carFrom(car.pickupLabel)].filter(Boolean).join(" · "),
      left: copy.carLeft(programmeTime(car.departedAtMillis, timeZone)),
    };
  });
}

/** One room's ID count: "2 of 2" when every guest's ID is checked. */
export function roomIdCount(room: HandoverRoom): {accepted: number; total: number; tone: "success" | "warning"} {
  const accepted = room.guests.filter((guest) => guest.idStatus === "accepted").length;
  return {accepted, total: room.guests.length, tone: accepted === room.guests.length ? "success" : "warning"};
}

/** The ID photos the desk may open in this room: accepted IDs only, as the read gives them. */
export function roomIdLinks(room: HandoverRoom): {key: string; label: string; href: string}[] {
  return room.guests.flatMap((guest) => [
    guest.frontUrl ? {key: `${guest.guestId}-front`, label: copy.openFront(guest.displayName), href: guest.frontUrl} : null,
    guest.backUrl ? {key: `${guest.guestId}-back`, label: copy.openBack(guest.displayName), href: guest.backUrl} : null,
    guest.visaUrl ? {key: `${guest.guestId}-visa`, label: copy.openVisa(guest.displayName), href: guest.visaUrl} : null,
  ].filter((link): link is {key: string; label: string; href: string} => link !== null));
}

const csvCell = (value: string) => /[",\n]/.test(value) ? `"${value.replaceAll('"', '""')}"` : value;

/** The rooming list as CSV: room, guest, arrival, departure and ID status. No ID numbers or images. */
export function roomingListCsv(view: HotelHandoverView): string {
  const lines = [copy.csvHeader.join(",")];
  for (const room of view.rooms) {
    for (const guest of room.guests) {
      lines.push([
        room.roomLabel ?? copy.noRoom,
        guest.displayName,
        room.arrivesAtMillis === null ? "" : programmeDayTime(room.arrivesAtMillis, view.timezone),
        room.departsAtMillis === null ? "" : programmeDayTime(room.departsAtMillis, view.timezone),
        copy.csvIdStatus[guest.idStatus],
      ].map(csvCell).join(","));
    }
  }
  return `${lines.join("\n")}\n`;
}

/** Saves the rooming list as a file in the browser; nothing is sent anywhere. */
export function downloadRoomingList(view: HotelHandoverView) {
  const url = URL.createObjectURL(new Blob([roomingListCsv(view)], {type: "text/csv;charset=utf-8"}));
  const link = document.createElement("a");
  link.href = url;
  link.download = copy.csvFile(view.hotelName);
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 0);
}
