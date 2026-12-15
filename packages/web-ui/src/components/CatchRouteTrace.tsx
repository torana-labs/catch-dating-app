import {CatchText} from "./CatchText";
import styles from "./CatchRouteTrace.module.css";

export interface CatchRouteTracePoint {
  latitude: number;
  longitude: number;
}

export interface CatchRouteTraceProps {
  /** The route's points, in order. */
  path: readonly CatchRouteTracePoint[];
  /** Where the guest is now, or null when it is not known. */
  marker: CatchRouteTracePoint | null;
  /** Names the drawing for assistive technology. */
  ariaLabel: string;
  /** The line under the drawing, such as how the marker updates. */
  help: string;
}

const margin = 10;
const span = 100 - margin * 2;

/**
 * A run or ride's route drawn as a line on the map ground, with a dot where
 * the guest is now. It is a sketch fitted to the route's own bounds, with no
 * map tiles, so it draws offline and needs no map provider. Nothing draws
 * when there are no points.
 */
export function CatchRouteTrace({ariaLabel, help, marker, path}: CatchRouteTraceProps) {
  const points = marker ? [...path, marker] : [...path];
  if (points.length === 0) return null;
  const latitudes = points.map((point) => point.latitude);
  const longitudes = points.map((point) => point.longitude);
  const minLatitude = Math.min(...latitudes);
  const minLongitude = Math.min(...longitudes);
  const latitudeSpan = Math.max(Math.max(...latitudes) - minLatitude, 0.000001);
  const longitudeSpan = Math.max(Math.max(...longitudes) - minLongitude, 0.000001);
  const project = (point: CatchRouteTracePoint) => ({
    x: margin + span * ((point.longitude - minLongitude) / longitudeSpan),
    y: 100 - margin - span * ((point.latitude - minLatitude) / latitudeSpan),
  });
  const line = path.map((point) => {
    const at = project(point);
    return `${at.x},${at.y}`;
  }).join(" ");
  const dot = marker ? project(marker) : null;
  return (
    <figure className={styles.trace}>
      <svg aria-label={ariaLabel} className={styles.drawing} role="img" viewBox="0 0 100 100">
        {line ? <polyline className={styles.route} points={line} /> : null}
        {dot ? <circle className={styles.marker} cx={dot.x} cy={dot.y} r="4" /> : null}
      </svg>
      <figcaption><CatchText tone="secondary" variant="body-meta">{help}</CatchText></figcaption>
    </figure>
  );
}
