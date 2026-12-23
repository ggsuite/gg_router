<!--
@license
Copyright (c) ggsuite

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Let a layer keep in use what lies below it

## Motivation

- A route that is a layer lies over the route it was opened from. What is
  below stays visible while the layer moves, but takes no touches, has no
  focus and is hidden from screen readers
- That is right for a page. A small panel that leaves most of the screen free
  has to let the user go on with what is behind it

## Strategy

- Leave the decision to the app. Whether a layer covers what is below cannot
  be seen from its route
- Change nothing for those who do not ask for it

## `coversBelow`

- `GgRouteOutlet` takes an optional function `coversBelow`. It gets the node of
  the page a layer shows and says whether the layer takes what lies below it
  out of use
- Without the function every layer covers, as before
- When a layer does not cover, touches that hit nothing in it reach the page
  below. Keyboard and screen readers reach it as well
- Several layers are asked one by one. The topmost one that covers ends what
  is in use

```dart
GgRouteOutlet(
  coversBelow: (page) => page.name != 'panel',
  // …
);
```

## What to mind

- A page that fills the screen and takes every touch still does so. Only free
  areas let a touch through
- What is below is also visible for good. Draw a background in the layer if it
  should not be

## Tests

- A layer that covers keeps touches from the page below, as before
- One that does not cover lets them through next to its own content
- All tests from before pass unchanged

## Open Points

- The function is asked for whole layers. There is no way to open only a part
  of a layer
