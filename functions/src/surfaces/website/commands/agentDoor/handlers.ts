import {approveEventPlanHandler} from "../approveEventPlan";
import {createPromotionKitHandler} from "../createPromotionKit";
import {importGuestListHandler} from "../importGuestList";
import {planEventHandler} from "../planEvent";
import {prepareEventUpdateHandler} from "../prepareEventUpdate";
import {sortTypedAnswersHandler} from "../sortTypedAnswers";
import type {CommandHandler} from "./mcp";

// The callable handler behind each agent tool, and behind each approval a
// person gives for one, by callable name. The tool
// list itself is generated from the catalog; door.test.ts fails when an
// agent command has no handler here.

export const AGENT_COMMAND_HANDLERS: Readonly<Record<string, CommandHandler>> =
  {
    importGuestList: (request) => importGuestListHandler(request),
    createPromotionKit: (request) => createPromotionKitHandler(request),
    planEvent: (request) => planEventHandler(request),
    approveEventPlan: (request) => approveEventPlanHandler(request),
    prepareEventUpdate: (request) => prepareEventUpdateHandler(request),
    sortTypedAnswers: (request) => sortTypedAnswersHandler(request),
  };
