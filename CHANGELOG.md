# Changelog

## 4.2.1 - 2027-01-01

### Changed

- Uncover the page below a closing layer, close layers faster
- Tell how a closing layer uncovers its page
- Keep the page still below a layer that is opened

## 4.2.0 - 2026-12-23

### Changed

- Let a layer keep in use what lies below it

## 4.1.0 - 2026-12-23

### Added

- A region that is a layer can be open at a page of its own: when `isPage` is
true for it, navigating to the region itself opens it. The URI names it with an
empty value, like `/?settings=`
- `_LAST_` opens a closed region where it was closed
- `isOpen` tells whether a region is open
- The saved state (`json`) keeps both, under the keys `__isOpen` and
`__lastChild`

### Changed

- A region that is a layer and has a page of its own shows that page when its
open child is removed from the tree. Before it was closed

## 4.0.0 - 2026-12-23

This is a major version: the route tree is kept in a `gg_tree`, and some
things behave differently than in version 3, see "Changed".

### Added

- Add a blog post about routes in a gg_tree
- Navigate on a given tree: `GgRouteTreeNode.fromTree` reads the routes from a
`gg_tree`. A `GgRouteScheme` tells how: `roleOf` with `GgRouteRole.route`,
`region` and `none`, `segmentOf`, `isPage`, `isLayer`, `defaultChildOf` and
`addsHistoryEntry`. A route the tree does not have is reported as the error
`GRC008510` instead of being created
- Regions, several active paths in one tree and one URI: `regions`,
`activeRegions`, `owner`, `regionName` and `close()`
- `navigateToTree` opens the route of any node of a given tree
- `refresh()` brings the routes in line with a given tree after data the scheme
reads have changed
- `uri`, `navigateToUri` and `applyUriParams` convert the position into a URI
and back. With a given tree, parameters having their initial value are left
out of the URI
- `GgRouteOutlet` shows the pages of a region with `pageTransition`,
`layerTransition`, `slideToSide`, `slideFromBottom`, `slideFromTop` and
`onMovingChange`
- `layers` and `GgRouteLayer` tell which pages lie over each other
- The position is data of the tree: `GgRouteTreeNode.tree` and `dataKey`
- The errors `GRC008511` for a URI parameter that cannot be read and
`GRC008512` for a name two active regions or parameters use in the URI
- `example` constructors for `GgRouteScheme`, `GgRouteLayer` and
`GgRouteTransition`

### Changed

- Upgrade the DNA
- Upgrade the SDK, the dependencies and the DNA
- Upgrade the SDK and the DNA and run migrate_doc_structure.dart
- Name the users in index.jsonc
- Use a general example for the case of URI segments
- BREAKING: `gg_tree` and `gg_json` are dependencies now. `path`,
`pathSegments` and `pathHashCode` of `GgRouteTreeNode` can only be read
- BREAKING: The text of a parameter in the URI is the one its `stringify`
function returns, not `toString()`
- BREAKING: A `/` within a query value is not written as `%2F` anymore
- BREAKING: A start URI that only has a query is applied. Before it was
ignored
- BREAKING: The start URI is applied before the first `GgRouter` is built, and
not after the default route was shown
- Fix what a review of the route tree has found
- Name refresh in index.jsonc

### Fixed

- Keep the route tree in a gg_tree
- `GgRouter.root` shows a new child
- A saved state that cannot be read does not keep the app from starting
anymore. It is reported to the error handler of the root node
- The saved state is only put together when `saveState` is set

## 3.4.0 - 2026-11-15

### Added

- Add a blog post about the SDK migration

### Changed

- Migrate to the latest Dart and Flutter SDK

## 3.3.1 - 2026-10-29

### Changed

- Make example a pub workspace member
- Make the URI test pass on Windows

## 3.3.0 - 2026-09-02

### Changed

- Use ggwsm in pipelines
- Install the dna_ggsuite DNA

## 3.2.0 - 2026-08-14

### Fixed

- Fix header issue
- Cleanup copy right headers. Update to dart 3.13. Auto fixes. Setup quick-check pipeline.

## 3.1.10 - 2026-08-14

## 3.1.9 - 2026-07-07

### Changed

- Switch to swift package manager

## 3.1.8 - 2024-09-04

### Added

- Add localization

### Changed

- Adjust some color things

## 3.1.7 - 2024-09-03

### Changed

- Update flutter SDK version + Fix some issues in the example

## 3.1.6 - 2024-04-13

### Changed

- Rework changelog + repository URL in pubspec.yaml
- 'Github Actions Pipeline'
- 'Github Actions Pipeline: Add SDK file containing flutter into .github/workflows to make github installing flutter and not dart SDK'

### Fixed

- ChangeLog

### Removed

- 'Pipline: Disable cache'

## 3.1.5 - 2024-04-13

### Changed

- ignore pubspec.lock

### Removed

- dependency to gg_install_gg, remove ./check script
- dependency to pana

## 3.1.4 - 2024-04-10

## 3.1.2 - 2024-01-01

- Update latest dependencies

## 3.1.1 - 2024-01-01

- Update library dependencies

## 3.1.0 - 2023-03-21

- Performance improvements for animations
- `GgNavigationPage`: Allow to overwrite back and close button

## 3.0.2 - 2023-02-23

- Breaking change: `GgNavigationPageRoot` takes a `GgNavigationPage` instead of `pageContent`,
`children` and `semanticLabels`.
- Breaking change: Renamed `visibleRoute` -> `stagedDescendants`
- Hand these parameters over to `GgNavigationPage` constructor.
- Use `showBackButton` constructor parameter of `GgNavigation` to show or hide back button.
- Fix an issue with updating the route tree
- Add `onShow`, `onNavigateToParent`, `onNavigateToChild` to `GgNavigationPage`
- Add `showCloseButton` to `GgNavigationPage`
- Handle over size for popover routes
- Fix `nameOfChildAnimatingOut` was null when popover was closed.
- Add a bunch of animations

## 2.0.0 - 2022-01-22

- Background color of `NavigationBar` can be null to allow clicks going widgets behind
- Added `parseJson(...)`
- Added `typedef GgNavigationPageBuilder`
- Simplified widget structure
- Use `GgShowInForeground` to define which widgets should be shown in the
foreground: a) the widget animated in or b) the widget animated out.
- Added `GgNavigationPage` to create deeply nested navigation pages similar
to `CupertinoPageScaffold` and `CupertinoNavigationBar`.
- Breaking changes:
- Animation callbacks are provided with the size of the enclosing widget

## 1.2.1 - 2022-01-22

- Upgraded dependencies
- Removed warnings
- Works on Flutter 2.10

## 1.2.0 - 2021-06-29

- Introduced `GgRouteChangeBuilder`
- Allow to set semantics label for a given route
- Allow to specify semantic labels for a given route path
- Store semantic label into JSON

## 1.1.0 - 2021-03-24

- Fixed issues with disposing the route tree
- Renamed `GgRouteTreeNode:child` into `GgRouteTreeNode:findOrCreateChild`
- Reintroduced `GgRouteTreeNode:child`
- Refined handling when a root and a default path is submitted to
GgRouterDelegate.
- `GgRouterDelegate` can take a pre-configured root node, which helps the route
tree be managed outside the widget hierarchy.
- `GgRouteTreeNode.newRoot()` was introduced to create root nodes.

## 1.0.1 - 2021-03-20

- Fixed a bug braking semantic labels

## 1.0.0 - 2021-03-19

- Added the option to define wild card routes using '*' as route name.

## 1.0.0-beta.5 - 2021-03-18

- Animations

- Route transitions can be animated now.

- Create a separate in and out animation

- Create different animations for different routes

- `GgPopoverRoute`

- was renamed in `GgPopoverRoute`

- Interface was changed slightly

- Index routes

- Index routes must not be named with empty name.

- They must get the name `*INDEX*.

- Renamed several identifiers.

## 1.0.0-beta.4 - 2021-03-13

- Save and restore route tree

## 1.0.0-beta.3 - 2021-03-11

- Added an index route example

## 1.0.0-beta.2 - 2021-03-10

- Fixed the unit tests for the example.

## 1.0.0-beta.1 - 2021-03-10

- The first public version of GgRouter.
