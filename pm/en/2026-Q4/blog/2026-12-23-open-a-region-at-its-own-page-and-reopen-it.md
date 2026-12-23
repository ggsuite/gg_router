<!--
@license
Copyright (c) ggsuite

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Open a region at its own page and reopen it

## Motivation

- A region that is a layer, such as settings lying over the content, counted
  as closed until one of its children was open. So it could not have an
  overview page of its own, although any route can
- A region that was closed forgot which child was open. `_LAST_` leads a route
  of the main path back to where the user left it, but did nothing for a
  closed region

## Strategy

- Answer the question "is this region open?" in one place, the new getter
  `isOpen`, and let layers, active regions and navigation ask it
- Add to the route data instead of giving what is there another meaning: the
  key `active` still means that this child is staged
- Write the tests first. The existing ones are unchanged

## A page of its own

- A region that is a layer and has a page is open when it is staged itself,
  also without a staged child
- `region.navigateTo('.')`, `navigateToTree` and the URI `/?settings=` open
  it there
- The outlet and the router delegate needed no change. They read the layers
  and the active regions

## Reopen where it was closed

- `close()` writes the key of the open child as `last` into the route data of
  the region. A dot stands for the page of the region itself
- `_LAST_` goes to that child, and from there down the path that is still
  stored in the nodes below
- Closing a closed region changes nothing. That matters, because every URI
  that does not name a region closes it
- The router follows a child that is renamed. When it is gone, `_LAST_` opens
  the default child, or the page of the region

```mermaid
stateDiagram-v2
  closed --> ownPage: navigateTo('.')
  closed --> child: navigateTo('/about')
  ownPage --> child: navigateTo('/about')
  child --> ownPage: navigateTo('.')
  ownPage --> closed: close()
  child --> closed: close()
  closed --> ownPage: _LAST_, closed at its page
  closed --> child: _LAST_, closed at a child
```

## Saved state

- The saved state only named staged children. It now also marks a region that
  is open at its own page, and names the place a closed one was left at
- States saved before are read as they were

## Changed behaviour

- `isPage` is true by default. A layer region that does not say otherwise now
  opens when somebody navigates to the region itself. Before, nothing was
  shown
- When the open child of such a region is removed from the tree, the region
  shows its own page, as a route does. Before, it was closed

## Open Points

- A region that is no layer and shows its own page is still not named by the
  URI
