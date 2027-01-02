import assert from "node:assert/strict";
import test from "node:test";
import {leftoverPictures, pageId, pictureStem, shortNames} from "./check_gallery_pictures.mjs";

const page = {path: "[P1 product surfaces]/Host/Events/Rows", component: "HostEventCloseOutRow", name: "Unmarked and marked"};

test("a page's pictures have the name the gallery's test gives them", () => {
  assert.equal(pageId(page), "P1 product surfaces/Host/Events/Rows/HostEventCloseOutRow/Unmarked and marked");
  assert.equal(pictureStem(pageId(page)), "corpus/p1_product_surfaces_host_events_rows_hosteventcloseoutrow_unmarked_and_marked_8b23bdfc");
  assert.throws(() => pageId({...page, path: "_eventsPath"}), /no text constant/u);
});

test("only the pictures of a page that is gone are left over", () => {
  const stem = pictureStem(pageId(page));
  const short = shortNames("const _referenceCases = <String, String>{\n  'Core/Menus/CatchMenuRow/All':\n      'menu_row',\n};\n");
  const kept = [`${stem}.light.png`, `${stem}@2.0.page-2.dark.png`, "menu_row.light.png"];
  const pages = [page, {path: "[Core]/Menus", component: "CatchMenuRow", name: "All"}];
  assert.deepEqual(leftoverPictures([...kept, "corpus/old_12345678.dark.png"], pages, short), ["corpus/old_12345678.dark.png"]);
});
