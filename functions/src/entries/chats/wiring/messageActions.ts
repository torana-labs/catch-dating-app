import {actOnEventChatMessageSpec} from
  "../../../domain/messaging/chats/eventChatMessageActions";
import {restrictAfterReport} from "../../../domain/safety/reporting";
import {callableWithLimits} from "../../../platform/callables/callable";
import {reportingDeps} from "../../safety/wiring/reportingDeps";

export const actOnEventChatMessage = callableWithLimits(
  {timeoutSeconds: 30, maxInstances: 20},
  actOnEventChatMessageSpec((reportId) =>
    restrictAfterReport(reportingDeps, reportId)));
