import {setEventPublicationHandler} from
  "../../../domain/events/progressiveSetup/callables";
import {publicationDependencies} from
  "../../../surfaces/website/commands/eventPublication";
import {eventManagers} from "../../../platform/callables/policies";
import {validateSetEventPublicationCallablePayload} from
  "../../../platform/generated/validators/setEventPublicationInput";
import {callable} from "../../../platform/callables/callable";

export const setEventPublication = callable({
  name: "setEventPublication",
  policy: eventManagers,
  input: validateSetEventPublicationCallablePayload,
  handler: (request) =>
    setEventPublicationHandler(request, publicationDependencies),
});
