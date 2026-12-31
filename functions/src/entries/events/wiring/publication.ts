import {publishEventSeriesHandler, setEventPublicationHandler} from
  "../../../domain/events/progressiveSetup/callables";
import {publicationDependencies} from
  "../../../surfaces/website/commands/eventPublication";
import {eventManagers, organizerManagers} from "../../../platform/callables/policies";
import {validateSetEventPublicationCallablePayload} from
  "../../../platform/generated/validators/setEventPublicationInput";
import {validatePublishEventSeriesCallablePayload} from
  "../../../platform/generated/validators/publishEventSeriesInput";
import {callable} from "../../../platform/callables/callable";

export const setEventPublication = callable({
  name: "setEventPublication",
  policy: eventManagers,
  input: validateSetEventPublicationCallablePayload,
  handler: (request) =>
    setEventPublicationHandler(request, publicationDependencies),
});

export const publishEventSeries = callable({
  name: "publishEventSeries",
  policy: organizerManagers,
  input: validatePublishEventSeriesCallablePayload,
  handler: (request) =>
    publishEventSeriesHandler(request, publicationDependencies),
});
