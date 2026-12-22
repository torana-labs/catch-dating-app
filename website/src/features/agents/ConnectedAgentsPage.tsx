import {
  CatchButton,
  CatchDialog,
  CatchEmptyState,
  CatchFlowLayout,
  CatchGroundCard,
  CatchIndexRow,
  CatchLoadingIndicator,
  CatchPageTabBar,
  CatchRoot,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {interpolateContent as fill} from "@content/interpolate";
import {connectedAgentsCopy as copy} from "../../content/agents";
import {publicSiteCopy} from "../../content/site";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../shared/site";
import {SignInButton} from "../account/SignInSheet";
import {agentName, connectedByLabel, dayLabel, organizerName, type ConnectedOrganizer} from "./agentsModel";
import {useConnectedAgentsController, type ConnectedAgentsController} from "./useConnectedAgentsController";

export function ConnectedAgentsPage() {
  return <ConnectedAgentsView {...useConnectedAgentsController()} />;
}

/**
 * /host/agents/: the outside AI agents a team connected to each organizer the
 * member manages, and disconnecting one. An owner sees the whole team's, any
 * other member their own. The page is private and out of search.
 */
export function ConnectedAgentsView(props: ConnectedAgentsController) {
  const {phase, organizer, organizers, confirming, result} = props;
  const signedOut = phase === "signedOut";
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader breadcrumbs={{links: [publicSiteCopy.forHosts], current: copy.title}} variant="host" />
      <WebsitePageMain id="connected-agents">
        <CatchFlowLayout
          kicker={signedOut ? copy.title : organizer ? organizerName(organizer.name) : undefined}
          lead={signedOut ? copy.signedOut.lead : copy.lead}
          navigation={organizers.length > 1 && organizer ? <CatchPageTabBar
            label={copy.organizer} onChanged={props.selectOrganizer} selected={organizer.organizerId} size="sm"
            options={organizers.map((item) => ({value: item.organizerId, label: organizerName(item.name)}))} /> : undefined}
          title={signedOut ? copy.signedOut.title : copy.title}
        >
          {phase === "loading" ? <CatchStack align="center" gap={8} role="status">
            <CatchLoadingIndicator />
            <CatchText tone="secondary" variant="body-small">{copy.loading}</CatchText>
          </CatchStack> : null}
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
            {/* Always here while the list is, so a screen reader hears what is put into it. */}
            <CatchStack role="status">
              {result ? <CatchText as="p" tone={result.ok ? "secondary" : "danger"} variant="body-small">
                {fill(result.ok ? copy.disconnected : copy.disconnectFailed, {agent: result.agent})}
              </CatchText> : null}
            </CatchStack>
            {organizer.agents.length ? <AgentList {...props} organizer={organizer} /> : <NoAgents {...props} />}
          </> : null}
        </CatchFlowLayout>
      </WebsitePageMain>
      <PublicSiteFooter variant="host" />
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

function AgentList({organizer, askDisconnect}: ConnectedAgentsController & {organizer: ConnectedOrganizer}) {
  return (
    <CatchSection dividers="between">
      {organizer.agents.map((agent) => {
        const name = agentName(agent.agentName);
        return <CatchIndexRow
          body={agent.scopes.map((scope) => scope.title).join(", ")}
          density="roomy"
          key={agent.connectionId}
          meta={fill(copy.lastActive, {time: dayLabel(agent.lastActiveAt)})}
          subtitle={connectedByLabel(agent)}
          title={name}
          footer={<CatchButton label={copy.disconnect} onPressed={() => askDisconnect(agent)}
            semanticsLabel={fill(copy.disconnectAgent, {agent: name})} size="sm" variant="secondary" />}
          wrap
        />;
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
