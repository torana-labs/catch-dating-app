"use client";

import {createContext} from "react";

/**
 * True at the end of a row or a table's line, and under a notice's copy. A
 * default CatchButton there is Flutter's `CatchButton.row`, whatever size its
 * caller names: 36px tall on a quiet fill, with no outline.
 */
export const CatchRowEndContext = createContext(false);
