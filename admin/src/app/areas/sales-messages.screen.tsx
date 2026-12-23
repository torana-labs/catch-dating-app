import type {AdminAreaRender} from "../adminAreaKit";
import {renderSales} from "./salesScreens";

const render: AdminAreaRender = (context) => renderSales(context, "messages");

export default render;
