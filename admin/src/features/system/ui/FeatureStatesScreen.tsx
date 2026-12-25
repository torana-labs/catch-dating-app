import {CatchIndexRow, CatchMetaRow, CatchPaneLayout, CatchSection, CatchStack, CatchText, CatchWorkspaceHeader} from "@catch/web-ui";
import {useState} from "react";
import {featureStates, type FeatureStateEntry} from "../api/featureStates";
import {
  featureStateFacts,
  featureStateGroups,
  featureStateSubtitle,
  isReviewDue,
  searchFeatureStates,
} from "../controllers/featureStateRows";

/** What is on: every feature with a switch or a missing last step, and what each one waits for. */
export function FeatureStatesScreen({entries = featureStates, onBack, today = new Date().toISOString().slice(0, 10)}: {
  entries?: readonly FeatureStateEntry[];
  onBack: () => void;
  /** The day reviews are compared with, as YYYY-MM-DD. */
  today?: string;
}) {
  const [query, setQuery] = useState("");
  const [openId, setOpenId] = useState<string | null>(null);
  const found = searchFeatureStates(entries, query);
  const open = found.find(({id}) => id === openId) ?? null;
  return (
    <CatchPaneLayout
      detail={open ? (
        <>
          <CatchWorkspaceHeader
            back={{label: "Back to the list", close: true, onPressed: () => setOpenId(null)}}
            kicker="What is on"
            title={open.title}
          />
          <CatchMetaRow entries={featureStateFacts(open)} />
        </>
      ) : (
        <CatchText as="p" tone="secondary" variant="body-small">
          Pick a feature to see why it is off and what happens next.
        </CatchText>
      )}
      detailOpen={open !== null}
      main={(
        <>
          <CatchWorkspaceHeader
            back={{label: "Back to System", onPressed: onBack}}
            filters={{search: {placeholder: "Search features", value: query, onChanged: setQuery}}}
            note="Compared with the live system every day"
            title="What is on"
          />
          {found.length === 0 ? (
            <CatchText as="p" tone="secondary" variant="body-small">No feature matches.</CatchText>
          ) : (
            <CatchStack gap={28}>
              {featureStateGroups.map(({state, title}) => {
                const group = found.filter((entry) => entry.state === state);
                return group.length === 0 ? null : (
                  <CatchSection count={group.length} key={state} title={title}>
                    {group.map((entry) => (
                      <CatchIndexRow
                        density="regular"
                        key={entry.id}
                        onTap={() => setOpenId(entry.id)}
                        selected={entry.id === open?.id}
                        subtitle={featureStateSubtitle(entry, today)}
                        title={entry.title}
                        trailing={isReviewDue(entry, today) ? (
                          <CatchText as="span" tone="warning" variant="label-action">Review</CatchText>
                        ) : undefined}
                        wrap
                      />
                    ))}
                  </CatchSection>
                );
              })}
            </CatchStack>
          )}
        </>
      )}
      pattern="queue"
    />
  );
}
