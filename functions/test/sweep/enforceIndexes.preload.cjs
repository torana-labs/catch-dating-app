"use strict";

// Preloaded into every emulator test, so a query production would refuse for
// want of an index fails there as well.
require("./firestoreIndexes.cjs").enforceIndexes();
