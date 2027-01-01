<!--
@license
Copyright (c) ggsuite

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Uncover the page below a closing layer

## Motivation

- `GgRouteOutlet` lets a layer slide out when it is closed. Some layers were
  gone at once, though, without any move
- It hit every layer that lies beside a page in the tree instead of below it,
  like settings that hang on the region itself
- A layer that did slide out seemed to hesitate. It hardly moved in the first
  half of its time, and hurried in the rest

## Strategy

- Treat such a layer like any other one. For the user it lies over the page it
  was opened from, wherever it is in the tree
- Change nothing for the app: no new parameter, no other tree
- Close a layer in the same way as it is opened

## Why the layer was gone

- The layers of a region are read from its staged path. While a layer beside a
  page is open, the page is not on that path. So it has no layer of its own
- When the layer was closed, the page came back as a new layer. New layers were
  put on top, and covered the one that was sliding out

```mermaid
flowchart LR
  R[region] --> H[home]
  R --> S[settings, a layer]
```

## What an outlet does now

- A new layer still goes on top. The exception is one that holds a closing layer
  in the tree: it goes right below that one
- It is there at once and does not slide in. The closing layer uncovers it
- It can be used from the first frame on, for a closing layer takes no touches
- The same holds the other way round. While a layer beside a page is opened, the
  page stands still until it is covered. Before, it slid away at the same time
- The layers that are on the screen keep their order. So a layer that is opened
  again while it slides out turns around, and the page stays below it

## The timing

- `curve` is used forward when a layer is opened, and was used backwards when it
  was closed. A curve that starts fast and ends slowly did the opposite then
- A closing layer now uses the flipped curve. With the default curve it has made
  84 % of its way after 100 of 340 ms. Before, it was 1 %
- Nothing changes for a curve that is the same in both directions, like
  `Curves.linear`. Pages that slide to the side are as before

## Tests

- A page is below a layer beside it that is opened, closed, or opened again
  while it closes, and takes touches at once
- The page stands still in both directions, also when the user turns around in
  the middle
- A layer that comes back goes between the ones above and below it
- A layer has made the same way after a quarter of the time, in both directions
- All tests from before pass unchanged

## Open Points

- A layer that is opened again while it closes speeds up slowly, for it keeps the
  curve it is on. Another curve would let it jump
