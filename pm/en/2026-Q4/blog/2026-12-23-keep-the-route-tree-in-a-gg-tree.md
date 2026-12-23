<!--
@license
Copyright (c) ggsuite

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Keep the route tree in a gg_tree

## Motivation

- gg_router had a tree of its own that grew with the widgets being built. An
  app that already describes its structure in a tree had to list its routes a
  second time, and a deep link could only be checked by building widgets
- There was one path. Two independent choices on one page, such as a category
  and a filter, could not both be a part of the URI
- The names, the order and the state of the routes were spread over nodes,
  streams and widgets

## Strategy

- Store structure and position as data in a `gg_tree`, and make
  `GgRouteTreeNode` a view on a node of it
- Offer a second way to start: navigate on a tree that is given
- Keep the public API and the format of saved states. The existing tests are
  the proof, none of their expectations was changed
- A tree that grows with its routes throws where it threw before. Reporting
  errors instead applies to given trees only
- Release it as a major version, because some URIs look different, see
  "Changed behaviour"

## Routes as data

- The staged child, the parameters and the semantic label of a node are
  stored under the key `route` of its data
- A change made to the tree from elsewhere moves the router. A node that is
  renamed is followed, also when its key is given to a sibling. When the
  staged node is removed, the position goes back to the next page
- Data under `route` the router cannot read count as absent
- Streams, error handlers and the marks of a running transition stay outside,
  because they are no data

## Navigate on a given tree

- `GgRouteTreeNode.fromTree` takes a tree, and a `GgRouteScheme` that tells
  how to read it: what is a route, what it is called in the URI, whether it
  has a page of its own
- All routes are known from the beginning. A path that does not exist is
  followed as far as possible, and the rest is reported as an error
- `navigateToTree` opens the route of any node, also within a region that
  lies in another region. A node that is no route leads to the route above,
  and so does everything below it
- The router observes its own data only. After a change of data the scheme
  reads, `refresh()` leads the position back to a page and fires `onChange`
  where the scheme answers differently

## Regions

- A region is a node whose children have a path of their own. The main region
  is the path of the URI, every other one a query parameter:
  `/articles?category=shoes/running&filter=size`
- A region keeps its position while it is not visible
- Each region decides whether moving within it adds an entry to the history
  of the browser. All changes of one frame make one entry
- A name stands for one thing in the URI. Regions that are active at the same
  time and the parameters of their staged nodes need different names. A name
  used twice is reported as an error, and the first one keeps it

```mermaid
flowchart LR
  A[articles] --> C{{region category}}
  A --> F{{region filter}}
  C --> S[shoes] --> R[running]
  F --> Z[size]
```

## Pages and layers

- `GgRouteOutlet` shows the pages of a region without having them listed
- It knows the direction: a later page comes from the right, an earlier one
  from the left. A route marked as a layer slides over the page it was opened
  from
- A user who turns around in the middle of a transition sees both pages go
  back the way they came
- Pages keep their state while they move and while a layer covers them
- `onMovingChange` tells when pages start to move and when all of them rest

## Changed behaviour

- A parameter with a `stringify` function uses it in the URI
- A `/` within a query value is not escaped anymore
- The query of a start URI without a path is applied
- The start URI is applied before the first `GgRouter` is built

## Fixes

- `GgRouter.root` shows a new child
- A saved state that cannot be read is reported and does not keep the app
  from starting anymore
- The saved state is only put together when somebody saves it

## Open Points

- The delegate builds no `Navigator`, so `showDialog` does not work below it
- The back button of Android is not handled
- Nodes added to a given tree do not complete the position by themselves.
  `refresh()` does
