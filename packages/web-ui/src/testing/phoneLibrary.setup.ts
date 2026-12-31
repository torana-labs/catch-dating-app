import {installCatchPhoneLibrary} from "../phone/installCatchPhoneLibrary";

// A page loads the full number check when its phone field is touched. A test
// types and submits within one tick, so it starts with the check already in;
// src/phone/catchPhone.test.ts and CatchFieldPhone.test.tsx cover the wait.
installCatchPhoneLibrary();
