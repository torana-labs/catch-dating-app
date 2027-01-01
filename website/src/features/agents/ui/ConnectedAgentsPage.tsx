import {
  CatchButton,
  CatchCheckboxInput,
  CatchDialog,
  CatchEmptyState,
  CatchFlowLayout,
  CatchGroundCard,
  CatchIndexRow,
  CatchPageTabBar,
  CatchRoot,
  CatchSection,
  CatchSkeleton,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {interpolateContent as fill} from "@content/interpolate";
import {agentOutcomeLabels, connectedAgentsCopy as copy} from "../../../content/agents";
import {hostHomeCopy} from "../../../content/hostHome";
import {publicSiteCopy} from "../../../content/site";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {SignInButton} from "../../account/ui/SignInSheet";
import {activityLabel, agentName, connectedByLabel, dayLabel, deadlineLabel, momentLabel, organizerName, usedTodayLabel, type ConnectedOrganizer} from "../model/agentsModel";
import type {AgentAccessController} from "../controllers/useAgentAccessController";
import type {AgentActivityController} from "../controllers/useAgentActivityController";
import type {AgentApprovalsController} from "../controllers/useAgentApprovalsController";
import {useConnectedAgentsController, type ConnectedAgentsController} from "../controllers/useConnectedAgentsController";

export function ConnectedAgentsPage() {
  return <ConnectedAgentsView {...useConnectedAgentsController()} />;
}

/**
 * /host/agents/: the outside AI agents a team connected to each organizer the
 * member manages, what each did, and disconnecting one. What the member's own
 * agents ask them to approve comes first, whichever organizer it is for. An owner sees the whole team's, any
 * other member their own. The page is private and out of search.
 */
export function ConnectedAgentsView(props: ConnectedAgentsController) {
  const {phase, organizer, organizers, confirming, result, access} = props;
  const signedOut = phase === "signedOut";
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader breadcrumbs={{links: [publicSiteCopy.forHosts, hostHomeCopy.crumb], current: copy.title}} variant="host" />
      <WebsitePageMain id="connected-agents">
        <CatchFlowLayout
          kicker={signedOut ? copy.title : organizer ? organizerName(organizer.name) : undefined}
          lead={signedOut ? copy.signedOut.lead : copy.lead}
          navigation={organizers.length > 1 && organizer ? <CatchPageTabBar
            label={copy.organizer} onChanged={props.selectOrganizer} selected={organizer.organizerId} size="sm"
            options={organizers.map((item) => ({value: item.organizerId, label: organizerName(item.name)}))} /> : undefined}
          title={signedOut ? copy.signedOut.title : copy.title}
        >
          {phase === "loading" ? <CatchSkeleton count={4} label={copy.loading} shape="rows" /> : null}
          {signedOut ? <CatchGroundCard ground="white" outlined>
            <CatchStack align="start"><SignInButton label={copy.signedOut.action} size="md" variant="primary" /></CatchStack>
          </CatchGroundCard> : null}
          {phase === "noOrganizers" ? <CatchEmptyState
            actions={<CatchButton href="/host/" label={copy.noOrganizers.action} size="md" variant="secondary" />}
            message={copy.noOrganizers.message} title={copy.noOrganizers.title} /> : null}
          {phase === "failed" ? <CatchEmptyState
            actions={<CatchButton label={copy.retry} onPressed={props.refresh} size="md" variant="secondary" />}
            message={copy.failed} /> : null}
          {phase === "ready" && organizer ? <>
            <Approvals {...props.approvals} />
            {/* Always here while the list is, so a screen reader hears what is put into it. */}
            <CatchStack role="status">
              {result ? <CatchText as="p" tone={result.ok ? "secondary" : "danger"} variant="body-small">
                {fill(result.ok ? copy.disconnected : copy.disconnectFailed, {agent: result.agent})}
              </CatchText> : access.saved ? <CatchText as="p" tone="secondary" variant="body-small">
                {fill(copy.change.saved, {agent: access.saved})}
              </CatchText> : null}
            </CatchStack>
            {organizer.agents.length ? <AgentList {...props} organizer={organizer} /> : <NoAgents {...props} />}
          </> : null}
        </CatchFlowLayout>
      </WebsitePageMain>
      <PublicSiteFooter variant="host" />
      <ChangeAccess {...access} />
      <CatchDialog
        cancel={{label: copy.confirm.cancel, onPressed: props.disconnecting ? null : props.keep}}
        confirm={{label: copy.confirm.confirm, onPressed: props.disconnecting ? null : props.disconnect, tone: "danger"}}
        message={copy.confirm.message}
        onClose={props.keep}
        open={confirming !== null}
        title={fill(copy.confirm.title, {agent: agentName(confirming?.agentName ?? "")})}
      />
    </CatchRoot>
  );
}

/** The same checkboxes as on the consent page, ticked as they are now. */
function ChangeAccess({agent, scopes, ticked, tick, save, saving, failed, close}: AgentAccessController) {
  const words = copy.change;
  return (
    <CatchDialog
      actions={<>
        <CatchButton label={words.cancel} onPressed={saving ? null : close} size="md" variant="secondary" />
        <CatchButton label={words.save} onPressed={save} size="md" status={saving ? "loading" : "idle"} variant="primary" />
      </>}
      closeLabel={words.cancel}
      onClose={close}
      open={agent !== null}
      recipe="content"
      subtitle={words.lead}
      title={fill(words.title, {agent: agentName(agent?.agentName ?? "")})}
    >
      <CatchStack gap={16}>
        {agent ? scopes.map((scope) => <CatchCheckboxInput description={scope.description} key={scope.id} label={scope.title}
          semanticLabel={scope.title} onChanged={saving ? null : (value) => tick(scope.id, value)} value={ticked.includes(scope.id)} />) : null}
        {failed ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{words.failed}</CatchText> : null}
      </CatchStack>
    </CatchDialog>
  );
}

function AgentList({organizer, access, askDisconnect, activity}: ConnectedAgentsController & {organizer: ConnectedOrganizer}) {
  return (
    <CatchSection dividers="between">
      {organizer.agents.map((agent) => {
        const name = agentName(agent.agentName);
        const open = activity.openId === agent.connectionId;
        return <CatchStack gap={8} key={agent.connectionId}><CatchIndexRow
          body={agent.blocked ? copy.blocked : agent.scopes.map((scope) => scope.title).join(" · ")}
          density="roomy"
          meta={fill(copy.lastActive, {time: dayLabel(agent.lastActiveAt)})}
          subtitle={connectedByLabel(agent)}
          title={name}
          footer={<>
            <CatchButton label={open ? copy.activity.hide : copy.activity.show} onPressed={() => activity.toggle(agent.connectionId)}
              semanticsLabel={fill(open ? copy.activity.hideFor : copy.activity.showFor, {agent: name})} size="sm" variant="secondary" />
            {/* It acts as whoever connected it, so only they may change it. */}
            {agent.mine && !agent.blocked && access.scopes.length ? <CatchButton label={copy.change.action} onPressed={() => access.open(agent)}
              semanticsLabel={fill(copy.change.actionFor, {agent: name})} size="sm" variant="secondary" /> : null}
            <CatchButton label={copy.disconnect} onPressed={() => askDisconnect(agent)}
              semanticsLabel={fill(copy.disconnectAgent, {agent: name})} size="sm" variant="secondary" />
          </>}
          wrap
        />{open ? <Activity {...activity} /> : null}</CatchStack>;
      })}
    </CatchSection>
  );
}

/** Text exactly as it will be sent, its own line breaks included. */
const paragraphs = (lines: readonly string[]) => lines.flatMap((line) => line.split("\n")).filter((line) => line.trim());

function Approvals({approvals, listFailed, decide, deciding, outcome}: AgentApprovalsController) {
  const words = copy.approvals;
  return <>
    <CatchStack gap={4} role="status">
      {(outcome ?? (listFailed ? {ok: false, lines: [words.listFailed]} : null))?.lines.map((line, index) =>
        <CatchText as="p" key={index} tone={outcome?.ok ? "secondary" : "danger"} variant="body-small">{line}</CatchText>)}
    </CatchStack>
    {approvals.length ? <CatchSection count={approvals.length} dividers="none" title={words.title}>
      {approvals.map((approval) => {
        const now = deciding?.approvalId === approval.approvalId ? deciding.decision : null;
        return <CatchGroundCard ground="white" key={approval.approvalId} outlined>
          <CatchStack gap={12}>
            <CatchStack gap={4}>
              <CatchText as="h3" variant="title-row">{approval.summary.headline}</CatchText>
              {paragraphs(approval.summary.lines).map((line, index) => <CatchText as="p" key={index} variant="body-small">{line}</CatchText>)}
            </CatchStack>
            <CatchText as="p" tone="secondary" variant="body-small">{fill(words.askedBy, {agent: agentName(approval.agentName),
              date: dayLabel(approval.requestedAt), deadline: deadlineLabel(approval.approveBy)})}</CatchText>
            <CatchStack direction="row" gap={8} wrap>
              {/* A whole event plan is read, changed and approved on its own page. */}
              {approval.eventId ? <CatchButton href={`/host/events/review/?eventId=${encodeURIComponent(approval.eventId)}`} label={words.review} size="md"
                variant="primary" /> : <CatchButton label={words.approve} onPressed={deciding ? null : () => decide(approval, "approve")} size="md"
                status={now === "approve" ? "loading" : "idle"} variant="primary" />}
              {/* An answer already given can only be finished. */}
              {approval.status === "approving" ? null : <CatchButton label={words.decline}
                onPressed={deciding ? null : () => decide(approval, "decline")} size="md"
                status={now === "decline" ? "loading" : "idle"} variant="secondary" />}
            </CatchStack>
          </CatchStack>
        </CatchGroundCard>;
      })}
    </CatchSection> : null}
  </>;
}

function Activity({phase, entries, today, showMore, loadingMore, retry}: AgentActivityController) {
  const words = copy.activity;
  if (phase === "loading") return <CatchSkeleton count={3} label={words.loading} shape="rows" />;
  if (phase === "failed") return <CatchStack align="start" gap={8}>
    <CatchText as="p" role="alert" tone="danger" variant="body-small">{words.failed}</CatchText>
    <CatchButton label={copy.retry} onPressed={retry} size="sm" variant="secondary" />
  </CatchStack>;
  return (
    <CatchSection
      container="tile"
      empty={<CatchText as="p" tone="secondary" variant="body-small">{words.empty}</CatchText>}
      footer={showMore ? <CatchStack align="start"><CatchButton label={words.more} onPressed={loadingMore ? null : showMore} size="sm"
        status={loadingMore ? "loading" : "idle"} variant="secondary" /></CatchStack> : undefined}
      note={usedTodayLabel(today)}
      title={words.title}
    >
      {entries.map((entry) => {
        const {title, people} = activityLabel(entry);
        return <CatchIndexRow density="compact" key={entry.activityId} status={agentOutcomeLabels[entry.outcome]}
          subtitle={[momentLabel(entry.at), people].filter(Boolean).join(" · ")} title={title} wrap />;
      })}
    </CatchSection>
  );
}

function NoAgents({copied, copyAddress}: ConnectedAgentsController) {
  return (
    <CatchGroundCard ground="white" outlined>
      <CatchStack align="start">
        <CatchStack gap={4}>
          <CatchText as="h2" variant="title-row">{copy.empty.title}</CatchText>
          <CatchText as="p" tone="secondary" variant="body-small">{copy.empty.message}</CatchText>
        </CatchStack>
        <CatchText as="p" variant="body">{copy.empty.address}</CatchText>
        <CatchButton label={copy.empty.copy} onPressed={() => copyAddress(copy.empty.address)} size="md" variant="secondary" />
        <CatchStack role="status">
          {copied ? <CatchText as="p" tone={copied === "copied" ? "secondary" : "danger"} variant="body-small">
            {copied === "copied" ? copy.empty.copied : copy.empty.copyFailed}
          </CatchText> : null}
        </CatchStack>
      </CatchStack>
    </CatchGroundCard>
  );
}
