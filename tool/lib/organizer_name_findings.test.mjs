import assert from "node:assert/strict";
import test from "node:test";
import {
  clubNameFindings,
  clubPaths,
  clubWirePaths,
  contractKeptNames,
  contractWireNames,
  remainingClubNames,
  renameWord,
  wireNameFindings,
} from "./organizer_name_findings.mjs";

const reader = (sources) => ({files: Object.keys(sources), read: (file) => sources[file]});

test("renameWord makes a club organizer the organizer", () => {
  assert.equal(renameWord("HostClubOrganizerSectionList"), "HostOrganizerSectionList");
  assert.equal(renameWord("host_club_organizer_section_list"), "host_organizer_section_list");
  assert.equal(renameWord("clubOrganizerIds"), "organizerIds");
  assert.equal(renameWord("clubsClubDetailTitle"), "organizersOrganizerDetailTitle");
});

test("Dart paths say organizer, except assets, tools, generated contracts and the subtype", () => {
  assert.deepEqual([...clubPaths([
    "packages/catch_organizers/lib/parts/club_card.dart",
    "packages/catch_organizers/lib/parts/club_card.g.dart",
    "packages/platform/lib/schema_contracts/generated/schemas/create_club_request.dart",
    "widgetbook/assets/fixtures/club_hero_portrait.jpg",
    "tool/design/club_names.dart",
    "packages/catch_events/lib/domain/runClub_format.dart",
  ])], [
    ["packages/catch_organizers/lib/parts/club_card.dart", "packages/catch_organizers/lib/parts/organizer_card.dart"],
    ["packages/catch_organizers/lib/parts/club_card.g.dart", "packages/catch_organizers/lib/parts/organizer_card.g.dart"],
  ]);
});

test("names the generated contracts declare keep club, unless an app type shares them", () => {
  const keep = contractKeptNames(reader({
    "packages/platform/lib/schema_contracts/generated/schemas/create_club_request.dart":
      "class CreateClubRequest { final String clubId = ''; final ClubHostDefaults? hostDefaults = null; }\n",
    "packages/catch_organizers/lib/domain/club_host_defaults.dart": "class ClubHostDefaults {}\n",
  }));
  assert.deepEqual([...keep].sort(), ["CreateClubRequest", "clubId"]);
});

test("Dart code names say organizer; strings, comments, kept names and the subtype stay", () => {
  const source = [
    "/// Shows a [Club] by `clubId`.",
    "class ClubCard {",
    "  final String label = 'club';",
    "  final String clubId = '';",
    "  String get _clubId => clubId;",
    "  bool get isClub => type == OrganizerType.club;",
    "  final runClub = 1;",
    "}",
    "enum LaunchAccessEventType { runClub }",
  ].join("\n");
  assert.deepEqual(remainingClubNames(source, new Set(["clubId"])), ["ClubCard", "isClub"]);
});

test("Flutter findings name club paths, club code names and club localization keys", () => {
  const findings = clubNameFindings(reader({
    "packages/l10n/lib/app_en.arb": JSON.stringify({
      clubsDetailTitle: "Club",
      "@clubsDetailTitle": {description: "Title."},
      hostsOrganizerTypeClub: "Club",
    }),
    "packages/catch_organizers/lib/parts/club_card.dart": "class ClubCard {}\n",
    "packages/catch_organizers/lib/parts/organizer_tile.dart": "final label = 'club';\n",
    "tool/copy/fixtures/club_sample.dart": "final captureClub = Club();\n",
  }));
  assert.deepEqual(findings.map(({path, detail}) => `${path}: ${detail}`), [
    "packages/catch_organizers/lib/parts/club_card.dart: Dart file or folder name says club; it is an organizer.",
    "packages/catch_organizers/lib/parts/club_card.dart: Dart names say club; they are organizers: ClubCard",
    "packages/l10n/lib/app_en.arb: Localization keys say club; they are organizers: clubsDetailTitle",
  ]);
});

test("contracts declare wire names, warehouse columns among them, and the subtype stays", () => {
  const schema = {
    "title": "EventDocument",
    "x-firestore-collection": "events",
    "required": ["eventId", "clubId"],
    "properties": {
      "eventId": {"type": "string"},
      "clubId": {"type": "string", "description": "The club that hosts it."},
      "compatibilityClubId": {"type": "string"},
      "organizerType": {"enum": ["club", "venue"]},
      "notificationType": {"enum": ["clubUpdate", "eventReminder"]},
      "club_id": {"type": "string"},
    },
  };
  assert.deepEqual(contractWireNames(schema).sort(), ["clubId", "clubUpdate", "club_id", "compatibilityClubId"]);
});

test("script and contract file names say organizer; Flutter, generated and migration files are not read", () => {
  assert.deepEqual([...clubWirePaths([
    "packages/web-ui/src/components/ClubCover.tsx",
    "contracts/firestore/club_memberships.schema.json",
    "functions/src/platform/generated/clubHosts.ts",
    "packages/catch_organizers/lib/parts/club_card.dart",
    "contracts/migrations/clubs_to_organizers.json",
    "functions/src/events/runClubFormat.ts",
  ])], [
    ["packages/web-ui/src/components/ClubCover.tsx", "packages/web-ui/src/components/OrganizerCover.tsx"],
    ["contracts/firestore/club_memberships.schema.json", "contracts/firestore/organizer_memberships.schema.json"],
  ]);
});

test("wire findings name contract names, script code names and club file names", () => {
  const findings = wireNameFindings(reader({
    "contracts/firestore/events.schema.json": JSON.stringify({properties: {clubId: {}, organizerType: {enum: ["club"]}}}),
    "functions/src/platform/hosts.ts": "export const clubHostIds = []; const event_club_key = 'club';\n",
    "functions/src/platform/clubHosts.ts": "export const ids = [];\n",
    "functions/src/platform/generated/types.ts": "export const clubId = 1;\n",
    "tool/check_organizer_nomenclature.mjs": "const clubWord = 1;\n",
    "docs/migrations/clubs_to_organizers.md": "clubId",
  }));
  assert.deepEqual(findings.map(({path, detail}) => `${path}: ${detail}`), [
    "contracts/firestore/events.schema.json: The contract declares clubId; say organizer.",
    "functions/src/platform/hosts.ts: clubHostIds names club in code; say organizer.",
    "functions/src/platform/clubHosts.ts: The file name says club; it is functions/src/platform/access/organizerHosts.ts.",
  ]);
});
