import type {Meta, StoryObj} from "@storybook/react-vite";
import {useEffect, type ReactNode} from "react";
import {MemoryRouter} from "react-router";
import {HostListingPage} from "../features/organizers/ui/HostListingPage";
import {WebsiteQueryProvider} from "../shared/query/queryClient";
import {bioLinkListing, bioLinkPage, bioLinkReadAt} from "./fixtures/bioLinkOrganizerPage";

// An organizer's page as someone opens it from a bio link, in iPhone Safari
// (tool/marketing/capture_manifest.json, organizer-web-page). Its own fixture,
// because a web capture can't read the generated organizer listings.
const meta = {
  title: "Marketing Website/Web captures/Organizer page",
  parameters: {layout: "fullscreen"},
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

/**
 * Scrolls past the site header and most of the cover photo, so one screen
 * holds what the page is for: the club, Follow, the next event and the links.
 * It waits for the fonts, which set the height of everything above.
 */
function ScrolledPastTheCover({children}: {children: ReactNode}) {
  useEffect(() => {
    void document.fonts.ready.then(() => {
      const name = document.querySelector("#profile h1");
      if (name) window.scrollTo(0, name.getBoundingClientRect().top + window.scrollY - 116);
    });
  }, []);
  return children;
}

/** /organizers/<slug>/ with a cover photo, the next event, the host's links and an event on another site. */
export const FromTheBio: Story = {
  render: () => (
    <WebsiteQueryProvider>
      <MemoryRouter initialEntries={[bioLinkPage.path]}>
        <ScrolledPastTheCover>
          <HostListingPage listing={bioLinkListing} ownerUid={null} page={bioLinkPage} readAt={bioLinkReadAt} />
        </ScrolledPastTheCover>
      </MemoryRouter>
    </WebsiteQueryProvider>
  ),
};
