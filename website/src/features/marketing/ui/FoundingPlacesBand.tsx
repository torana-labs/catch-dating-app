import {type CatchBandGround, catchBandColor, CatchBandHeader, CatchStack, CatchSurface, CatchTable, type CatchTableColumn} from "@catch/web-ui";
import {foundingPlacesCopy} from "@content/foundingPlaces";
import {interpolateContent as fill} from "@content/interpolate";
import {useFoundingPlaces} from "../controllers/useFoundingPlaces";

const copy = foundingPlacesCopy.table;

interface CityRow {
  key: string;
  city: string;
  places: string;
  days: number;
}

const columns: readonly CatchTableColumn<CityRow>[] = [
  {key: "city", label: copy.city},
  {key: "places", label: copy.places, align: "end"},
  {key: "days", label: copy.days, kind: "number"},
];

/** /pricing/'s founding places: every city's open places and free days, live. It draws nothing while no city has a place. */
export function FoundingPlacesBand({ground, id, kicker, lead, title}: {
  ground?: CatchBandGround;
  id: string;
  kicker?: string;
  lead?: string;
  title: string;
}) {
  const {cities, city} = useFoundingPlaces();
  if (!city) return null;
  const titleId = `${id}-title`;
  const rows = cities.map((item): CityRow => ({
    key: item.slug,
    city: item.label,
    places: item.open ? fill(copy.placesOf, {count: item.placesLeft, cap: item.cap}) : foundingPlacesCopy.city.full,
    days: item.trialDays,
  }));
  return (
    <CatchSurface aria-labelledby={titleId} as="section" block="band" color={catchBandColor(ground)} id={id}>
      <CatchStack gap={40}>
        <CatchBandHeader ground={ground} kicker={kicker} kickerAccent="coral" lead={lead} size="section" title={title} titleId={titleId} />
        <CatchTable columns={columns} density="compact" label={copy.label} rows={rows} />
      </CatchStack>
    </CatchSurface>
  );
}
