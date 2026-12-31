import {useTestRecordsController} from "../controllers/useTestRecordsController";
import {TestRecordsScreen} from "./TestRecordsScreen";

/** Test records as the shell routes it. */
export function TestRecordsRouteScreen(props: Parameters<typeof useTestRecordsController>[0]) {
  return <TestRecordsScreen controller={useTestRecordsController(props)} />;
}
