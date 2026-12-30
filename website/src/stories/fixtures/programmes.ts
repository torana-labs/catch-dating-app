const base = 1_800_500_000_000;
const hour = 3_600_000;

/** Deterministic story and test fixtures; never a live programme or token. */
export const programmeFixtures = {
  token: "fixture-programme-token.signature00",
  guestIds: {
    programId: "fixture-program",
    programTitle: "Aditi & Kabir",
    householdLabel: "Mehra family",
    members: [
      {guestId: "fixture-guest-1", displayName: "Neha Mehra", status: "accepted" as const},
      {guestId: "fixture-guest-2", displayName: "Rohan Mehra", status: "submitted" as const},
      {guestId: "fixture-guest-3", displayName: "Kamla Mehra", status: "missing" as const},
      {guestId: "fixture-guest-4", displayName: "Kiara Mehra", status: "askedAgain" as const},
    ],
  },
  hotelHandover: {
    programId: "fixture-program",
    hotelId: "fixture-hotel",
    hotelName: "Lakeview Haveli",
    programTitle: "Aditi and Kabir's wedding",
    timezone: "Asia/Kolkata",
    organizerName: "Meher Shah Weddings",
    counts: {rooms: 3, guests: 5, idsAccepted: 3, idsMissing: 1},
    rooms: [
      {roomLabel: "118", arrivesAtMillis: base, departsAtMillis: base + 96 * hour, guests: [
        {guestId: "g-ritu", displayName: "Ritu Kapoor", idStatus: "pending" as const, idKind: null, numberLast4: null, frontUrl: null, backUrl: null, visaUrl: null},
      ]},
      {roomLabel: "214", arrivesAtMillis: base, departsAtMillis: base + 96 * hour, guests: [
        {guestId: "g-neha", displayName: "Neha Mehra", idStatus: "accepted" as const, idKind: "aadhaar" as const, numberLast4: "3307", frontUrl: "https://example.com/front-neha", backUrl: "https://example.com/back-neha", visaUrl: null},
        {guestId: "g-rohan", displayName: "Rohan Mehra", idStatus: "accepted" as const, idKind: "passport" as const, numberLast4: "9921", frontUrl: "https://example.com/front-rohan", backUrl: null, visaUrl: null},
      ]},
      {roomLabel: "230", arrivesAtMillis: base + 2 * hour, departsAtMillis: base + 96 * hour, guests: [
        {guestId: "g-arjun", displayName: "Arjun Iyer", idStatus: "missing" as const, idKind: null, numberLast4: null, frontUrl: null, backUrl: null, visaUrl: null},
        {guestId: "g-meera", displayName: "Meera Iyer", idStatus: "accepted" as const, idKind: "licence" as const, numberLast4: "1180", frontUrl: "https://example.com/front-meera", backUrl: null, visaUrl: null},
      ]},
    ],
    incomingCars: [
      {tripId: "trip-1", plateDisplay: "RJ 27 TA 4471", vehicleLabel: "Innova", pickupLabel: "Udaipur airport, gate 2",
        departedAtMillis: base - 20 * 60_000, passengerCount: 3, passengers: [
          {displayName: "Neha Mehra", people: 1, roomLabel: "214"},
          {displayName: "Rohan Mehra", people: 1, roomLabel: "214"},
          {displayName: "Ritu Kapoor", people: 1, roomLabel: "118"},
        ]},
      {tripId: "trip-2", plateDisplay: "RJ 27 TB 9012", vehicleLabel: "Sedan", pickupLabel: null,
        departedAtMillis: base - 5 * 60_000, passengerCount: 2, passengers: [
          {displayName: "Kiran Shah", people: 2, roomLabel: null},
        ]},
    ],
    urlsExpireAtMillis: base + 600_000,
    expiresAtMillis: base + 168 * hour,
  },
  driverTrip: {
    programId: "fixture-program",
    tripId: "T-041",
    programTitle: "Aditi & Kabir",
    status: "enRoute" as const,
    vehicleClassLabel: "Innova",
    plateDisplay: "RJ 27 TA 4471",
    pickupLabel: "Udaipur airport, gate 2",
    destinationLabel: "Lakeview Haveli, main porch",
    departedAtMillis: base,
    passengerCount: 6,
    passengers: [
      {name: "The Mehra family", passengers: 4, luggageUnits: 6},
      {name: "Ritu Kapoor and Neel", passengers: 2, luggageUnits: 3},
    ],
    expiresAtMillis: base + 24 * hour,
  },
  runSheet: {
    programId: "fixture-program",
    vendorId: "fixture-vendor",
    vendorName: "Lantern Lane Travels",
    programTitle: "Aditi & Kabir",
    timezone: "Asia/Kolkata",
    functions: [
      {functionId: "f-mehendi", name: "Mehendi", venueName: "Garden lawn", startsAtMillis: base, endsAtMillis: base + 3 * hour},
      {functionId: "f-sangeet", name: "Sangeet", venueName: "Durbar hall", startsAtMillis: base + 4 * hour, endsAtMillis: base + 7 * hour},
      {functionId: "f-wedding", name: "Wedding", venueName: "Lakeside", startsAtMillis: base + 27 * hour, endsAtMillis: base + 31 * hour},
    ],
    trips: [
      {tripId: "t-1", status: "arrived" as const, plateDisplay: "RJ 27 TA 4471", pickupLabel: "Udaipur airport", destinationLabel: "Lakeview Haveli", departedAtMillis: base - 2 * hour, arrivedAtMillis: base - hour, passengerCount: 6},
      {tripId: "t-2", status: "enRoute" as const, plateDisplay: "RJ 27 TB 1102", pickupLabel: "Lakeview Haveli", destinationLabel: "Durbar hall", departedAtMillis: base + 3.5 * hour, arrivedAtMillis: null, passengerCount: 5},
    ],
    expiresAtMillis: base + 168 * hour,
  },
  /** The run sheet's clock in stories: the Sangeet is on. */
  runSheetNow: base + 5 * hour,
  family: {
    programId: "fixture-program",
    programTitle: "Aditi & Kabir",
    timezone: "Asia/Kolkata",
    startsAtMillis: base,
    endsAtMillis: base + 52 * hour,
    serverTimeMillis: base - 45 * 24 * hour,
    guestCount: 312,
    householdCount: 118,
    householdsRepliedCount: 80,
    functions: [
      {functionId: "f-mehendi", name: "Mehendi", startsAtMillis: base, venueName: "Garden lawn", invitedCount: 240, rsvpAttending: 184, rsvpMaybe: 12, rsvpPending: 30, expectedHeads: 201},
      {functionId: "f-sangeet", name: "Sangeet", startsAtMillis: base + 4 * hour, venueName: "Durbar hall", invitedCount: 312, rsvpAttending: 266, rsvpMaybe: 9, rsvpPending: 28, expectedHeads: 290},
      {functionId: "f-wedding", name: "Wedding", startsAtMillis: base + 27 * hour, venueName: "Lakeside", invitedCount: 312, rsvpAttending: 298, rsvpMaybe: 2, rsvpPending: 10, expectedHeads: 321},
    ],
    foodNeeds: [
      {need: "jain" as const, guestCount: 64},
      {need: "vegan" as const, guestCount: 18},
      {need: "nutAllergy" as const, guestCount: 7},
    ],
    rooms: {held: 62, assigned: 58},
    branding: {color: "marigold" as const, coverImagePath: null, creditLine: "Meher Shah Weddings"},
    expiresAtMillis: base + 76 * hour,
  },
  hampers: {
    programId: "fixture-program",
    hotelId: "fixture-hotel",
    hotelName: "Lakeview Haveli",
    programTitle: "Aditi & Kabir",
    counts: {rooms: 4, placed: 2},
    rooms: [
      {roomKey: "214", roomLabel: "214", stayId: "s-214", guestCount: 2, status: "placed" as const, placedAtMillis: base, photoUrl: "https://example.com/hamper-214", revision: 2},
      {roomKey: "216", roomLabel: "216", stayId: "s-216", guestCount: 2, status: "placed" as const, placedAtMillis: base + 120_000, photoUrl: null, revision: 1},
      {roomKey: "220", roomLabel: "220", stayId: "s-220", guestCount: 3, status: "pending" as const, placedAtMillis: null, photoUrl: null, revision: 0},
      {roomKey: "230", roomLabel: "230", stayId: "s-230", guestCount: 4, status: "pending" as const, placedAtMillis: null, photoUrl: null, revision: 0},
    ],
    urlsExpireAtMillis: base + 600_000,
    expiresAtMillis: base + 48 * hour,
  },
};
