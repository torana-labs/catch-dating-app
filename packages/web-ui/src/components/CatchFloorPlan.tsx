import type {CSSProperties} from "react";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";
import styles from "./CatchFloorPlan.module.css";

/** A table, seat row, court or zone, drawn in its own shape. */
export type CatchFloorPlanShape = "round" | "rect" | "row" | "court" | "zone";

export interface CatchFloorPlanUnit {
  id: string;
  label: string;
  shape: CatchFloorPlanShape;
}

/** Where a unit sits on the plan, as shares (0 to 1) of the plan's width and height. */
export interface CatchFloorPlanPosition {
  id: string;
  left: number;
  top: number;
  width: number;
  height: number;
}

export interface CatchFloorPlanProps {
  title: string;
  subtitle: string;
  units: readonly CatchFloorPlanUnit[];
  positions: readonly CatchFloorPlanPosition[];
  /** The guest's unit, outlined in the accent. */
  assignedUnitId: string;
  /** The unit the host has confirmed, filled. */
  confirmedUnitId?: string | null;
  /** The legend and the label read on the guest's unit, such as "Your table" and "Confirmed". */
  assignedLabel: string;
  confirmedLabel: string;
  /** The word on the guest's unit, such as "You". */
  selfLabel: string;
}

/**
 * A room's floor plan at a live event: every table, row, court or zone in
 * its shape and place, the guest's own unit outlined in the accent and, once
 * the host confirms it, filled. The plan keeps a 4:3 shape at any width.
 */
export function CatchFloorPlan({
  assignedLabel,
  assignedUnitId,
  confirmedLabel,
  confirmedUnitId,
  positions,
  selfLabel,
  subtitle,
  title,
  units,
}: CatchFloorPlanProps) {
  const unitById = new Map(units.map((unit) => [unit.id, unit]));
  return (
    <section aria-label={title} className={styles.plan}>
      <CatchStack align="start" direction="row" gap={12} justify="between">
        <CatchStack gap={4}>
          <CatchText as="h3" variant="title-row">{title}</CatchText>
          <CatchText as="p" tone="secondary" variant="body-meta">{subtitle}</CatchText>
        </CatchStack>
        <CatchStack gap={4}>
          <span className={styles.legend} data-state="assigned"><CatchText variant="body-meta">{assignedLabel}</CatchText></span>
          <span className={styles.legend} data-state="confirmed"><CatchText variant="body-meta">{confirmedLabel}</CatchText></span>
        </CatchStack>
      </CatchStack>
      <div className={styles.canvas}>
        {positions.map((position) => {
          const unit = unitById.get(position.id);
          if (!unit) return null;
          const assigned = assignedUnitId === unit.id;
          const confirmed = confirmedUnitId === unit.id;
          const place: CSSProperties = {
            blockSize: `${position.height * 100}%`,
            inlineSize: `${position.width * 100}%`,
            insetBlockStart: `${position.top * 100}%`,
            insetInlineStart: `${position.left * 100}%`,
          };
          return (
            <div
              className={styles.unit}
              data-assigned={assigned || undefined}
              data-confirmed={confirmed || undefined}
              data-shape={unit.shape}
              key={unit.id}
              style={place}
            >
              <CatchText variant="label-kicker">{unit.label}</CatchText>
              {assigned ? (
                <strong aria-label={confirmed ? confirmedLabel : assignedLabel}>
                  <CatchText variant="label-action">{selfLabel}</CatchText>
                </strong>
              ) : null}
            </div>
          );
        })}
      </div>
    </section>
  );
}
