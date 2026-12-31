import {lazy} from "react";
import type {AdminAreaRender} from "../adminAreaKit";

const TestRecordsRouteScreen = lazy(() => import("../../features/testRecords/ui/TestRecordsRouteScreen").then((m) => ({default: m.TestRecordsRouteScreen})));

const render: AdminAreaRender = ({setError, setNotice}) => <TestRecordsRouteScreen onError={setError} onNotice={setNotice} />;

export default render;
