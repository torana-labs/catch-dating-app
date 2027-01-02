import preset, {oneWayToWriteDates} from "@catch/web-config/eslint";

export default [
  ...preset,
  // Founding places works out when a day ends in a zone, and names the zone.
  {...oneWayToWriteDates, ignores: ["src/features/settings/controllers/useFoundingPlacesController.ts"]},
];
