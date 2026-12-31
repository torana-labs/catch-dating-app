import type {Meta, StoryObj} from "@storybook/react-vite";
import {sampleAskOutmorePage, type AskOutmoreShow} from "../features/askOutmore/api/askOutmoreRepository";
import {AskOutmoreScreen} from "../features/askOutmore/ui/AskOutmoreScreen";

const meta = {
  title: "Admin Dashboard/Routes",
  parameters: {catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

const at = (show: AskOutmoreShow, more: object = {}) => {
  const page = sampleAskOutmorePage(show);
  return {show, setShow: () => {}, questions: page.questions, status: page, loadState: "ready" as const, retry: () => {}, more: null, ...more};
};

export const AskOutmoreRouteStory: Story = {
  name: "Ask Outmore",
  parameters: {catchComponent: {id: "route_ask_outmore", states: ["unanswered", "all", "load-error"]}},
  render: () => <AskOutmoreScreen controller={at("unanswered", {more: () => {}})} />,
};

export const AskOutmoreAllStory: Story = {
  name: "Ask Outmore · all questions",
  render: () => <AskOutmoreScreen controller={at("all")} />,
};

export const AskOutmoreErrorStory: Story = {
  name: "Ask Outmore · could not load",
  render: () => <AskOutmoreScreen controller={at("unanswered", {questions: [], status: null, loadState: "error"})} />,
};
