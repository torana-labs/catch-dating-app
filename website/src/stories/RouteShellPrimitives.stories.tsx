import {CatchPageBody, CatchStack, CatchText} from "@catch/web-ui";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {PageShell, WebsitePageMain} from "../shared/site/PageShell";

const meta = {
  title: "Marketing Website/Shared/Route Shells",
  parameters: {
    catchComponentRegistry: {
      path: "design/website/components.json",
    },
    catchRouteContract: {
      path: "design/website/routes.json",
    },
  },
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

export const PageShellStory: Story = {
  name: "Page shell",
  parameters: {
    catchComponent: {
      id: "shared_page_shell",
      routeIds: ["home", "host", "claim", "claim_lookup", "not_found", "organizer_search", "organizer_listing_canonical", "organizer_listing_legacy"],
      states: ["page-shell", "website-main"],
    },
  },
  render: () => (
    <PageShell pageClassName="home-page">
      <WebsitePageMain aria-label="Storybook page shell preview">
        <CatchPageBody constrainToContentWidth gutter>
          <CatchStack gap={8}>
            <CatchText variant="label-kicker">Route shell</CatchText>
            <CatchText as="h1" variant="page-title">Shared page shell</CatchText>
            <CatchText as="p" tone="secondary" variant="body">App routes wrap the page; feature sections own the content.</CatchText>
          </CatchStack>
        </CatchPageBody>
      </WebsitePageMain>
    </PageShell>
  ),
};
