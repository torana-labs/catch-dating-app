import {CatchButton, CatchEmptyState, CatchIndexRow, CatchPaneLayout, CatchRail, CatchSection, CatchSkeleton, CatchWorkspaceHeader} from "@catch/web-ui";
import type {ReactNode} from "react";
import {dueLabel, stageLabel} from "../model/salesLabels";
import type {SalesDealsController} from "../controllers/useSalesDealsController";

export type SalesDealsModel = Pick<SalesDealsController,
  "scope" | "setScope" | "search" | "setSearch" | "columns" | "counts" | "truncated"> &
  Partial<Pick<SalesDealsController, "isLoading" | "isFailed" | "retry">>;

/**
 * The Deals board: pipeline and pilots together, one column per stage. A
 * board is a rail of sections of rows (no hand-made grid); a row opens its host.
 */
export function SalesDealsScreen({model, onOpenHost, companyTotals}: {
  model: SalesDealsModel;
  onOpenHost: (organizerId: string) => void;
  /** The company pipeline totals, with their own controller; left out for a sales associate. */
  companyTotals?: ReactNode;
}) {
  const loaded = !model.isLoading && !model.isFailed;
  const count = (value: number) => loaded ? {count: value} : {};
  return (
    <CatchPaneLayout pattern="wide-table" main={<>
      <CatchWorkspaceHeader title="Deals" {...count(model.scope === "mine" ? model.counts.mine : model.counts.team)}
        note={model.truncated ? "showing the first 200 · search to find the rest" : null}
        views={{items: [{value: "team", label: "Team", ...count(model.counts.team)}, {value: "mine", label: "Mine", ...count(model.counts.mine)}],
          value: model.scope, label: "Whose deals", onChanged: (value) => model.setScope(value as "team" | "mine")}}
        filters={{search: {placeholder: "Search hosts", value: model.search, onChanged: model.setSearch}}} />
      {model.isFailed ? <CatchEmptyState title="Deals could not be loaded"
        actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={model.retry ?? null} />} /> :
        model.isLoading ? <CatchSkeleton label="Loading deals" shape="rows" /> : null}
      {loaded ? <CatchRail label="Stages" itemWidth={232} wrap="never">
        {model.columns.map((column) => (
          <CatchSection key={column.value} title={column.label} count={column.cards.length} dividers="none">
            {column.cards.map(({deal, name}) => (
              <CatchIndexRow key={deal.opportunityId} title={name} titleVariant="body-small" onTap={() => onOpenHost(deal.organizerId)}
                subtitle={[deal.nextStep ?? stageLabel(deal.stage), deal.nextStepAt ? dueLabel(deal.nextStepAt).text : null]
                  .filter(Boolean).join(" · ")} />
            ))}
          </CatchSection>
        ))}
      </CatchRail> : null}
      {companyTotals}
    </>} />
  );
}
