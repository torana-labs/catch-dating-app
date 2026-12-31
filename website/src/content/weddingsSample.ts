import {brand} from "./brand.ts";

// The open sample wedding (/weddings/sample/): the words around the views,
// and the one made-up Friday every view reads. All fictional; nothing on the
// page is saved or sent.

/** 11 December 2026 and the days after it, India time. */
const at = (day: number, clock: string) => Date.parse(`2026-12-${day}T${clock}:00+05:30`);

export type WeddingSampleViewId =
  "planner" | "vendor" | "guest" | "guest-reply" | "guest-ids" | "driver" | "hotel" | "family";
export type WeddingSampleRole = "planner" | "guest" | "driver" | "hotel" | "family";

export const weddingSamplePath = "/weddings/sample/";

export const weddingSampleCopy = {
  kicker: "Sample wedding",
  title: "Walk through a wedding’s Friday.",
  lead: "58 guests are landing in Udaipur for Aditi and Kabir. Here are ten of them. Look at the same arrivals as the planner, a guest, a driver, the hotel desk and the family, and change something to see who else sees it.",
  madeUp: "Made-up people and places. Nothing you do here is saved or sent.",
  overview: `${brand.name} for weddings`,
  rolesLabel: "Look at it as",
  clockLabel: "Friday 11 December",
  clock: (time: string) => `Friday, ${time}`,
  startAgain: "Start again",
  /** The afternoon in four moments. `next` moves the clock for every view at once. */
  moments: [
    {at: at(11, "12:20"), title: "The first car is on its way to the hotel.",
      body: "Six people left the airport at 12:05 pm. Four more are still in the air, and Arjun has messaged that his flight is 30 minutes late.", next: "Next: the first car arrives"},
    {at: at(11, "12:35"), title: "The first car has arrived.",
      body: "The Mehras, Ritu and Neel are at the hotel. The second car waits for the late flight.", next: "Next: send the second car"},
    {at: at(11, "13:50"), title: "The second car has left the airport.",
      body: "Arjun, Meera, Kiran and Leela are on board. The hotel desk can see them coming.", next: "Next: the second car arrives"},
    {at: at(11, "14:15"), title: "Everyone is at the hotel.",
      body: "Both trips are recorded, with their plates and times, ready to match against the car vendor’s bill.", next: null},
  ],
  setUp: {
    title: "Set this up for your wedding",
    lead: "Apply with a real wedding. We set it up with you, from the guest list to the car vendors.",
    action: "Set this up for your wedding",
  },
  roles: {
    planner: {
      label: "Planner",
      views: [{id: "planner", label: "Friday arrivals"}, {id: "vendor", label: "What the car vendor sees"}],
    },
    guest: {
      label: "Guest",
      views: [{id: "guest", label: "Their weekend"}, {id: "guest-reply", label: "Their reply"}, {id: "guest-ids", label: "IDs for the hotel"}],
    },
    driver: {label: "Driver", views: [{id: "driver", label: "The trip"}]},
    hotel: {label: "Hotel desk", views: [{id: "hotel", label: "The rooming list"}]},
    family: {label: "Family", views: [{id: "family", label: "The numbers"}]},
  } satisfies Record<WeddingSampleRole, {label: string; views: readonly {id: WeddingSampleViewId; label: string}[]}>,
  /** What each view is, how its person opens it, and what to try. */
  views: {
    planner: {title: "You are the planner", address: "/weddings/aditi-and-kabir/live",
      body: `A short version of the planner’s arrivals board. Planners run the whole wedding in ${brand.stores.hostAppName}, on a laptop or a phone.`,
      attempt: "Give Kiran and Leela a room, or check Rohan’s ID. Then look at the hotel desk."},
    vendor: {title: "You are the car vendor", address: "/runsheet/lantern-lane-travels",
      body: "The page a vendor opens from a link: the functions and their own trips. No guest names.",
      attempt: "Move the afternoon along and watch the trips change."},
    guest: {title: "You are Ritu, flying in with Neel", address: "/itinerary/kapoor-family",
      body: "The page a household opens from its own link. No app and no login.",
      attempt: "Open “Their reply”, say Neel is coming to the Haldi, and it joins their weekend."},
    "guest-reply": {title: "You are Ritu, replying for two", address: "/rsvp/kapoor-family",
      body: "The page a household replies on: each person, each function, food, travel and whether messages are welcome.",
      attempt: "Say Neel is coming to the Haldi, then send the reply. The family’s count goes up by one."},
    "guest-ids": {title: "You are Ritu, sending IDs for check-in", address: "/ids/kapoor-family",
      body: "The page a household sends its IDs from. In this sample there is nothing to upload.",
      attempt: "Add Neel’s ID, then check it as the planner."},
    driver: {title: "You are the driver", address: "/trip/first-car",
      body: "The page a driver opens from a trip link: who is in the car, how many bags and where to go. No phone numbers.",
      attempt: "Each trip has its own link. Move the afternoon along to see the next one."},
    hotel: {title: "You are at Lakeview Haveli’s front desk", address: "/hotel/lakeview-haveli",
      body: "The page the desk opens from its link: its own guests, their rooms, and the cars on their way.",
      attempt: "The rooming list downloads as a spreadsheet file. ID photos don’t open in this sample."},
    family: {title: "You are Aditi’s parents", address: "/family/aditi-and-kabir",
      body: "A view-only link with numbers. No names, phone numbers or room numbers.",
      attempt: "Change a reply as the guest and the numbers here follow."},
  } satisfies Record<WeddingSampleViewId, {title: string; address: string; body: string; attempt: string}>,
  tryThis: "Try this",
  replySaved: "Your reply is in, for this sample only. The planner and the family see it now.",
  idSaved: (name: string) => `${name}’s ID is in. In this sample no photo is taken. The planner checks it next.`,
  planner: {
    kicker: "Aditi and Kabir’s wedding",
    title: "Friday arrivals",
    landing: "Landing",
    inTheAir: "In the air",
    onTheWay: "On the way",
    atHotel: "At the hotel",
    needsYou: "Needs you",
    nothing: "Nothing needs you right now.",
    late: (flight: string, time: string) => `${flight} now lands at ${time}`,
    lateBody: (minutes: number) => `Arjun messaged that it is ${minutes} minutes late. The second car waits for him and Meera.`,
    noRoom: (names: string) => `${names} have no room yet`,
    noRoomBody: (hotel: string, room: string) => `${hotel} has room ${room} free.`,
    giveRoom: (room: string) => `Give them ${room}`,
    checkId: (name: string) => `${name}’s ID is waiting for a check`,
    checkIdBody: "The hotel can open it once you accept it.",
    accept: "Accept",
    cars: "Cars",
    car: (vehicle: string, plate: string) => `${vehicle} · ${plate}`,
    carLine: (people: number, names: string) => `${people} people: ${names}`,
    carWaiting: "Waits for the late flight",
    carLeft: (time: string) => `Left ${time}`,
    carArrived: (time: string) => `Arrived ${time}`,
    arrivals: "Who lands when",
    room: (room: string) => `Room ${room}`,
    roomNeeded: "No room yet",
    landed: (time: string) => `Landed ${time}`,
    lands: (time: string) => `Lands ${time}`,
    from: (flight: string, city: string) => `${flight} from ${city}`,
    replies: "Latest reply",
    repliedHaldi: (coming: boolean) => coming ? "Neel is coming to the Haldi" : "Neel hasn’t said yes to the Haldi",
    household: "Ritu and Neel",
  },
} as const;

export interface WeddingSampleGuest {
  id: string;
  name: string;
  room: string | null;
  idCheck: "missing" | "submitted" | "accepted";
}

/** The made-up Friday: who lands, in which car, to which room. */
export const weddingSampleWorld = {
  programId: "sample-wedding",
  title: "Aditi & Kabir",
  timezone: "Asia/Kolkata",
  planner: "Meher Shah Weddings",
  hotel: {id: "sample-haveli", name: "Lakeview Haveli", porch: "Lakeview Haveli, main porch"},
  airport: "Udaipur airport, gate 2",
  vendor: "Lantern Lane Travels",
  leaves: at(14, "11:00"),
  linkEnds: at(20, "12:00"),
  /** The room the planner can still give out. */
  spareRoom: "231",
  parties: [
    {id: "mehra", names: "the Mehra family", car: 0, flight: "ZZ 1871", city: "Mumbai", iata: "BOM", lands: at(11, "11:40"), lateMinutes: 0, bags: 5, guests: [
      {id: "sample-neha", name: "Neha Mehra", room: "214", idCheck: "accepted"},
      {id: "sample-rohan", name: "Rohan Mehra", room: "214", idCheck: "submitted"},
      {id: "sample-kamla", name: "Kamla Mehra", room: "216", idCheck: "accepted"},
      {id: "sample-kiara", name: "Kiara Mehra", room: "216", idCheck: "accepted"},
    ]},
    {id: "kapoor", names: "Ritu and Neel", car: 0, flight: "ZZ 1871", city: "Mumbai", iata: "BOM", lands: at(11, "11:40"), lateMinutes: 0, bags: 3, guests: [
      {id: "sample-ritu", name: "Ritu Kapoor", room: "118", idCheck: "accepted"},
      {id: "sample-neel", name: "Neel Kapoor", room: "118", idCheck: "missing"},
    ]},
    {id: "shah", names: "Kiran and Leela", car: 1, flight: "ZZ 2140", city: "Mumbai", iata: "BOM", lands: at(11, "13:10"), lateMinutes: 0, bags: 2, guests: [
      {id: "sample-kiran", name: "Kiran Shah", room: null, idCheck: "accepted"},
      {id: "sample-leela", name: "Leela Shah", room: null, idCheck: "accepted"},
    ]},
    {id: "iyer", names: "Arjun and Meera", car: 1, flight: "ZZ 655", city: "Chennai", iata: "MAA", lands: at(11, "13:25"), lateMinutes: 30, bags: 2, guests: [
      {id: "sample-arjun", name: "Arjun Iyer", room: "230", idCheck: "accepted"},
      {id: "sample-meera", name: "Meera Iyer", room: "230", idCheck: "accepted"},
    ]},
  ] satisfies readonly {id: string; names: string; car: 0 | 1; flight: string; city: string; iata: string; lands: number; lateMinutes: number; bags: number;
    guests: readonly WeddingSampleGuest[]}[],
  cars: [
    {tripId: "T-041", vehicle: "Innova", plate: "RJ 27 TA 4471", left: at(11, "12:05"), arrived: at(11, "12:35")},
    {tripId: "T-042", vehicle: "Innova", plate: "RJ 27 TB 9012", left: at(11, "13:50"), arrived: at(11, "14:15")},
  ],
  functions: [
    {id: "sample-mehendi", name: "Mehendi", venue: "Garden lawn", dress: "Greens and yellows", starts: at(11, "16:00"), ends: at(11, "19:00"), invited: 240, coming: 184, maybe: 12, pending: 6},
    {id: "sample-haldi", name: "Haldi", venue: "Courtyard", dress: "Yellow, nothing precious", starts: at(12, "10:00"), ends: at(12, "12:00"), invited: 140, coming: 96, maybe: 4, pending: 3},
    {id: "sample-sangeet", name: "Sangeet", venue: "Durbar hall", dress: "Festive", starts: at(12, "20:00"), ends: at(12, "23:00"), invited: 312, coming: 266, maybe: 9, pending: 4},
    {id: "sample-wedding", name: "Wedding", venue: "Lakeside", dress: "Traditional", starts: at(13, "17:00"), ends: at(13, "21:00"), invited: 312, coming: 298, maybe: 2, pending: 2},
  ],
  family: {guests: 312, households: 118, replied: 116, roomsHeld: 62, roomsGiven: 58, jain: 64, vegan: 18, nutAllergy: 7},
} as const;
