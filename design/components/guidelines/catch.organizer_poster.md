A framed picture: it fills its frame, rounds the corners and can carry something on top.

**Registry:** `catch.organizer_poster` · In this system: none. `Catch.OrganiserCard` is filed here too, but it is another piece; see the end.

## When to use
Use for a picture that stands by itself on a page or a share card: an event's photo, its artwork, or a still map. A picture that runs edge to edge at the top of a screen is not framed.

## What you provide
`media`, the picture. `mediaOverlay` for what sits on it, such as a badge in a corner.

## How it adapts
It takes the size of its parent, so give it a width and a shape (`AspectRatio`). It has no padding, outline or shadow.

## States and motion
One resting look. The caller loads the picture, shows its placeholder and gives it a label for screen readers; the frame adds none of them.

<!-- generated:flutter:start -->
## Flutter

`catch.organizer_poster`:
- `CatchPosterImage`
<!-- generated:flutter:end -->

## Not this piece
- `CatchNetworkImage` loads a picture, `CatchGradedImage` tints one. Put either inside as `media`.
- `CatchPolaroid` is a photo of a person.
- `Catch.OrganiserCard` shows an organiser: logo, name, a line about them, and follow. The website draws it as `CatchOrganizerCard`.
