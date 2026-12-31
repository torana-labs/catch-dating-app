import {CatchButton, CatchCtaSection, CatchDeviceFrame, CatchPageTabBar, CatchRoot, CatchStack, CatchSurface, CatchText} from "@catch/web-ui";
import type {ReactNode} from "react";
import {brand} from "@content/brand";
import {weddingsCopy} from "@content/weddings";
import {weddingSampleCopy as copy, weddingSampleWorld as world, type WeddingSampleRole, type WeddingSampleViewId} from "@content/weddingsSample";
import {EmbeddedLinkPageContext, PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {HouseholdRsvpView} from "../../householdRsvp/ui/HouseholdRsvpPage";
import {ProgrammeDriverTripView} from "../../programmes/ui/ProgrammeDriverTripPage";
import {ProgrammeFamilyView} from "../../programmes/ui/ProgrammeFamilyPage";
import {ProgrammeGuestIdsView} from "../../programmes/ui/ProgrammeGuestIdsPage";
import {ProgrammeHotelHandoverView} from "../../programmes/ui/ProgrammeHotelHandoverPage";
import {ProgrammeItineraryView} from "../../programmes/ui/ProgrammeItineraryPage";
import {ProgrammeRunSheetView} from "../../programmes/ui/ProgrammeRunSheetPage";
import {downloadRoomingList} from "../../programmes/model/programmeHotelHandoverModel";
import {programmeTime} from "../../programmes/model/programmeLinkModel";
import {useWeddingSampleController, type WeddingSampleController} from "../controllers/useWeddingSampleController";
import {driverTrip, familyView, guestIds, hotelHandover, momentOf, plannerBoard, roleOfView, vendorRunSheet} from "../model/weddingSampleModel";
import {WeddingSamplePlannerBoard} from "./WeddingSamplePlannerBoard";

const nothing = () => undefined;
const still = {refresh: nothing, refreshing: false};
const roles = Object.keys(copy.roles) as WeddingSampleRole[];
const applyHref = "/weddings/#apply";

/** The open view: the planner's board, or the very page that person opens from their link, over the sample's Friday. */
function SampleView({sample}: {sample: WeddingSampleController}): ReactNode {
  const {state, reply, ids} = sample;
  switch (sample.view) {
  case "planner":
    return <WeddingSamplePlannerBoard acceptId={sample.acceptId} board={plannerBoard(state)} giveRoom={sample.giveRoom} />;
  case "vendor":
    return <ProgrammeRunSheetView now={momentOf(state).at} screen={{kind: "ready", view: vendorRunSheet(state)}} {...still} />;
  case "guest":
    return <ProgrammeItineraryView credential={null} screen={{kind: "ready", view: state.household}} {...still} />;
  case "guest-reply":
    return <HouseholdRsvpView credential={null} refreshing={false} {...reply} />;
  case "guest-ids":
    return <ProgrammeGuestIdsView choose={nothing} draft={{guestId: null, kind: "aadhaar", front: null, back: null, pending: false, notice: ids.notice}}
      open={ids.add} save={nothing} screen={{kind: "ready", view: guestIds(state)}} setKind={nothing} {...still} />;
  case "driver":
    return <ProgrammeDriverTripView screen={{kind: "ready", view: driverTrip(state)}} timezone={world.timezone} {...still} />;
  case "hotel":
    return <ProgrammeHotelHandoverView download={downloadRoomingList} screen={{kind: "ready", view: hotelHandover(state)}} {...still} />;
  case "family":
    return <ProgrammeFamilyView screen={{kind: "ready", view: familyView(state)}} {...still} />;
  }
}

/**
 * The open sample wedding (/weddings/sample/): one made-up Friday seen as the
 * planner, a guest, a driver, the hotel desk and the family. The guest,
 * driver, hotel, vendor and family views are the real link pages; the
 * planner's is a short board drawn for the page. Moving the afternoon on, or
 * changing something in one view, shows in all of them. Nothing is saved or sent.
 */
export function WeddingSamplePage() {
  const sample = useWeddingSampleController();
  const moment = momentOf(sample.state);
  const role = roleOfView(sample.view);
  const views: readonly {id: WeddingSampleViewId; label: string}[] = copy.roles[role].views;
  const about = copy.views[sample.view];
  return (
    <CatchRoot format="nightsOut" theme="day">
      <PublicSiteHeader variant="host" />
      <WebsitePageMain id="top">
        <CatchSurface aria-labelledby="wedding-sample-title" as="section" block="band">
          <CatchStack gap={12}>
            <CatchText tone="danger" variant="label-kicker">{copy.kicker}</CatchText>
            <CatchText as="h1" id="wedding-sample-title" variant="display-hero">{copy.title}</CatchText>
            <CatchText tone="secondary" variant="body-lead">{copy.lead}</CatchText>
            <CatchText variant="label-action">{copy.madeUp}</CatchText>
          </CatchStack>
        </CatchSurface>
        {/* The view's own id, so a link to #hotel lands here with the hotel desk open. */}
        <CatchSurface aria-label={about.title} as="section" block="band" color="tile" id={sample.view}>
          <CatchSurface block="floating" padding="md">
            <CatchStack align="center" collapseBelow="medium" direction="row" gap={16} justify="between">
              <CatchStack aria-live="polite" gap={4}>
                <CatchText tone="info" variant="label-kicker">{copy.clock(programmeTime(moment.at, world.timezone))}</CatchText>
                <CatchText as="h2" variant="title-bar">{moment.title}</CatchText>
                <CatchText tone="secondary" variant="body-small">{moment.body}</CatchText>
              </CatchStack>
              {moment.next ? <CatchButton label={moment.next} onPressed={sample.advance} trailingIcon="forward" />
                : <CatchButton label={copy.startAgain} onPressed={sample.restart} variant="secondary" />}
            </CatchStack>
          </CatchSurface>
          <CatchPageTabBar label={copy.rolesLabel} onChanged={(next) => sample.openView(copy.roles[next as WeddingSampleRole].views[0].id)}
            options={roles.map((id) => ({value: id, label: copy.roles[id].label}))} selected={role} />
          <CatchStack gap={8}>
            <CatchText as="h2" variant="display-sm">{about.title}</CatchText>
            <CatchText variant="body">{about.body}</CatchText>
            <CatchText tone="secondary" variant="body-small">{`${copy.tryThis}: ${about.attempt}`}</CatchText>
          </CatchStack>
          {views.length > 1 ? (
            <CatchPageTabBar label={copy.roles[role].label} onChanged={(next) => sample.openView(next as WeddingSampleViewId)}
              options={views.map((view) => ({value: view.id, label: view.label}))} selected={sample.view} size="sm" />
          ) : null}
          <CatchDeviceFrame address={`${brand.web.domain}${about.address}`} kind="browser">
            <EmbeddedLinkPageContext.Provider key={sample.view} value><SampleView sample={sample} /></EmbeddedLinkPageContext.Provider>
          </CatchDeviceFrame>
        </CatchSurface>
        <CatchCtaSection actions={[{label: copy.setUp.action, href: applyHref}, {label: copy.overview, href: "/weddings/"}]} ground="indigo"
          lead={copy.setUp.lead} title={copy.setUp.title} />
      </WebsitePageMain>
      <PublicSiteFooter tagline={weddingsCopy.foot.body} variant="host" wordmark={weddingsCopy.foot.title} />
    </CatchRoot>
  );
}
