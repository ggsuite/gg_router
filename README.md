# GgRouter - Easy Routing for Flutter

`GgRouter` is a simple _and_ powerful routing package for Flutter. Just define
your nested routes. Add query parameters. Define the route transitions. GgRouter
will do the rest for you:

- GgRouter selects the right widgets for rendering
- GgRouter restores the previous route state.
- GgRouter performs only necessary animations.
- GgRouter parses the URI and applies it to your application state.
- GgRouter synchronizes route tree changes to the browser URI.

Additionally, GgRouter allows you to create index routes, default routes,
wildcard routes, assign semantic labels to routes. With `GgNavigationPage` a page
based hierarchical navigation system is provided. And finally, it can backup
and restore the complete route tree as JSON.

## Demo Video

Klick [here](https://www.youtube.com/watch?v=b9wYtl0eySU) to watch a YouTube
demo of GgRouter.

![Features](https://github.com/inlavigo/gg_router/raw/master/img/gg_router_short.gif)

## Content

- [GgRouter - Easy Routing for Flutter](#ggrouter---easy-routing-for-flutter)
  - [Demo Video](#demo-video)
  - [Initialize GgRouter](#initialize-ggrouter)
  - [Define routes](#define-routes)
    - [Page routes](#page-routes)
    - [Popover routes](#popover-routes)
    - [Nested routes](#nested-routes)
  - [Handling fallbacks](#handling-fallbacks)
    - [Index route](#index-route)
    - [Default route](#default-route)
    - [Wildcard routes](#wildcard-routes)
  - [Navigation](#navigation)
    - [Navigate absolutely](#navigate-absolutely)
    - [Navigate relatively](#navigate-relatively)
    - [Navigate to last route](#navigate-to-last-route)
    - [Navigation Bars](#navigation-bars)
  - [URI query params](#uri-query-params)
    - [Define query params](#define-query-params)
    - [Access query params](#access-query-params)
    - [Query params in the URI](#query-params-in-the-uri)
  - [Animations](#animations)
    - [Animate route transitions](#animate-route-transitions)
    - [Route specific animations](#route-specific-animations)
  - [Page Navigation](#page-navigation)
  - [Navigate on a given tree](#navigate-on-a-given-tree)
    - [Read the tree with a scheme](#read-the-tree-with-a-scheme)
    - [Regions](#regions)
    - [Layers and transitions](#layers-and-transitions)
    - [The position as a URI](#the-position-as-a-uri)
    - [The position is data](#the-position-is-data)
    - [When the tree changes](#when-the-tree-changes)
  - [More stuff](#more-stuff)
    - [Save and restore route state](#save-and-restore-route-state)
    - [Rebuild widget on route changes](#rebuild-widget-on-route-changes)
    - [Add semantic labels to routes](#add-semantic-labels-to-routes)
    - [Error handling](#error-handling)
  - [Example](#example)
  - [Features and bugs](#features-and-bugs)

## Initialize GgRouter

To initialize `GgRouter`, create a `MaterialApp.router(...)` instance
and provide it with an instance of `GgRouterDelegate` and
`GgRouterInformationParser`.

~~~dart
class MyApp extends StatelessWidget {
  MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      routerDelegate: GgRouterDelegate(
        child: Scaffold(
          body: GgRouterExample(),
        ),
      ),
      routeInformationParser: GgRouteInformationParser(),
    );
  }
}
~~~

## Define routes

### Page routes

Use the `GgRouter` widget to add routes to your application structure:

~~~dart
@override
Widget build(BuildContext context){
  return GgRouter(
    {
      'sports':         _sports,
      'transportation': _transportation,
      'places':         _places
    }
  );
}
~~~

Each of these routes will replace its siblings when being selected.

### Popover routes

To show a route in front of existing content, create a popover route:

~~~dart
GgPopoverRoute(
  // ...
  name: 'popover',          // The route which will open the popover
  base: _myWidget,          // The regular content
  popover: _myDialog,       // The popover
  inAnimation: _rotateIn,   // The appearing animation
  outAnimation: _rotateOut, // The disappearing animation
),
~~~

### Nested routes

You can arbitrarily nest these routes. Just place another `GgRouter` widget
within one of the routes. Child `GgRouter` widgets do not need to be direct
children.

## Handling fallbacks

### Index route

To define a default route which is shown when none of the routes is selected,
add a route with name `'_INDEX_'`:

~~~dart
GgRouter(
  {
    '_INDEX_': _index,
    'sports': _sports,
    // ...
  }
);
~~~

### Default route

Chose a default route when no `_INDEX` route is defined by using the
`defaultRoute` parameter.

~~~dart
GgRouter(
  {
    'sports': _sports,
    // ...
  },
  defaultRoute: 'sports'
);
~~~

### Wildcard routes

If you want to handle arbitrary route names, e.g., parsing an ID from the URI,
you can setup a wild card route using `*` as route name:

~~~dart
return GgRouter(
  {
    // ...
    '*': _wildCardPage,
  },
  /// ...
);
~~~

To get the name of the actual route, use `GgRouter.of(context).routeName`:

~~~dart
Widget _wildCardPage(BuildContext context) {
  final routeName = GgRouter.of(context).routeName;
  // ... do something with the routeName
}
~~~

## Navigation

### Navigate absolutely

Use `GgRouter.of(context).navigateTo('/sports/football')` to absolutely navigate
to the football page, no matter where you currently are in your application.

### Navigate relatively

- Use `GgRouter.of(context).navigateTo('./dialog/')` to navigate to the direct child.
- Use `GgRouter.of(context).navigateTo('..')` to navigate to the parent.
- Use `GgRouter.of(context).navigateTo('../../')` to navigate to the grand parent.
- Use `GgRouter.of(context).navigateTo('../transportation/')` to navigate to a sibling.

### Navigate to last route

When you switch to a route, you might want to open the child route that was
opened when you left the route the last time. Use the `_LAST_` keyword to
activate this route:

~~~dart
GgRouter.of(context).navigateTo('/sports/_LAST_');
~~~

### Navigation Bars

Navigation buttons and `GgRouter` widgets can be used side by side. Navigation
elements can use `GgRouter.of(context)` to perform various routing operations:

- Use `GgRouter.of(context).navigateTo('...')` to navigate to a route.
- Use `GgRouter.of(context).routeNameOfActiveChild` to find out which child
  route is currently visible.
- Use `GgRouter.of(context).indexOfActiveChild` to find out which of the items
  in a `BottomNavigationBar` need to be styled as visible elements.
- Use `GgRouter.of(context).onActiveChildChange` to rebuild the navigation bar,
  when the visible child changes.

## URI query params

### Define query params

Use `GgRouteParams` to define a list of query params that are shown in the URI.

~~~dart
GgRouteParams(
  params: {
    'a': GgRouteParam<bool>(seed: false),
    'b': GgRouteParam<int>(seed: 5),
    'c': GgRouteParam<String>(seed: 'hello'),
  },
  child: // ...
}
~~~

The param names `a`, `b`, and `c` must only be used one time in a route path.
Different route paths can define the same parameter names. When switching a
route, also the route parameters will change.

### Access query params

To use the value of a query param in a widget, use these method:

- Use `GgRouter.of(context).param('a')?.value` to get or set the value of the
  query param `a`.
- Use `GgRouter.of(context).param('a')?.stream` to observe value changes of
  query param `a`.

### Query params in the URI

- The text of a param in the URI is the one its `stringify` function returns.
  Without one, `toString()` is used for types that are no text, number or
  boolean.
- A `/` within a query value is written as it is, not as `%2F`.
- A start URI that only has a query, like `/?a=true`, sets the params. The
  position stays the restored or the default one.
- The start URI is applied before the first `GgRouter` is built. So the
  widgets are built for the page of the URI at once, and not for the default
  route first.

## Animations

### Animate route transitions

`GgRouter` offers a simple way to animate route transitions. Use `inAnimation`
and `outAnimation` to define animations that are applied to the appearing and
the disappearing route:

~~~dart
builder: (context) {
  return GgRouter(
    // ...
    inAnimation: (context, animation, child, size)
      => Transform.scale(scale: animation.value, child: child),
    outAnimation: (context, animation, child, size)
      => Transform.scale(scale: 1.0 - animation.value, child: child),
  );
},
~~~

With the possibility to define separate in and out animations, you can create
advanced transitions. E.g., move an appearing widget in from the left side and
out from the right side. Use the provided `size` parameter to define how far
animated widgets should be moved.

### Route specific animations

To find out which route is currently fading in or fading out, use the following
methods within your animation callback:

- `GgRouter.of(context).indexOfChildAnimatingOut`
- `GgRouter.of(context).nameOfChildAnimatingOut`
- `GgRouter.of(context).indexOfChildAnimatingIn`
- `GgRouter.of(context).nameOfChildAnimatingIn`

~~~dart
Widget _moveOut(
  BuildContext context,
  Animation animation,
  Widget child,
) {
  final w = MediaQuery.of(context).size.width;
  final h = MediaQuery.of(context).size.height;
  final index = GgRouter.of(context).indexOfChildAnimatingOut;

  final toRight = Offset(w * (animation.value), 0);
  final toBottom = Offset(0, h * (animation.value));
  final toLeft = Offset(w * (-animation.value), 0);

  Offset offset = index == 0
      ? toLeft
      : index == 1
          ? toBottom
          : toRight;

  return Transform.translate(
    offset: offset,
    child: child,
  );
}
~~~

## Page Navigation

With `GgNavigationPage` we provide a simple way to create nested navigation
pages:

![Features](img/gg_navigation_page.gif)

To create pages as shown in the animation, just nest instances of
`GgNavigationPage` inside each other:

~~~dart
Widget build(context){
  return GgNavigationPageRoot(
    pageContent: (context) => _parentPage;
    children: {
      'child': (context) => GgNavigationPage(
        pageContent: (_) => Container(
          color: Color(0xFF555555),
          child: _childPage,
        children: {
          'grand-child': (_) => GgNavigationPage(
                pageContent: _grandChildPage
        },
      )
    },
  );
}
~~~

The code above will create the following page hierarchy:

~~~txt
  |-root
    |-child
      |-grand-child
~~~

These things are done by the package for you:

- Setup `GgRouter` to match the page hierarchy.
- Show a navigation bar at the top of your pages
- Configure back and close button on the navigation page
- Sync browser URL and page position

To see an example, launch `example/lib/main.dart`, click on "Sports" at the
top, click on "Basketball" at the bottom, and then click on the "basketball" in
the center of the screen.

## Navigate on a given tree

By default the route tree grows with the `GgRouter` widgets that are built. If
your app already describes its structure in a [gg_tree](https://pub.dev/packages/gg_tree),
let the router navigate on that tree. All routes are known from the beginning:
a deep link is checked before any widget is built, and no route has to be listed
a second time.

~~~dart
final tree = Tree<Json>(key: 'shop', data: {'isPage': true}, children: [
  Tree<Json>(key: 'articles', data: {'isPage': true}),
  Tree<Json>(key: 'checkOut', data: {}, children: [
    Tree<Json>(key: 'address', data: {'isPage': true}),
    Tree<Json>(key: 'payment', data: {'isPage': true}),
  ]),
]);

final root = GgRouteTreeNode.fromTree(
  tree,
  scheme: GgRouteScheme(
    segmentOf: (node) => GgRouteScheme.kebabCase(node.key),
    isPage: (node) => node.data['isPage'] == true,
  ),
);

GgRouterDelegate(
  root: root,
  child: GgRouteOutlet(builder: (context, node) => buildPage(node.tree)),
);
~~~

The `GgRouteScheme` tells the router how to read your tree. Navigating to
`/check-out`, which has no page of its own, leads to `/check-out/address`.
`root.navigateToTree(node)` opens the route of any node of the tree.

No route is ever created in a given tree. Navigating to a route the tree does
not have, e.g. `/check-out/gift`, goes as far as the path exists and reports the
error `GRC008510` to the [error handler](#error-handling).

### Read the tree with a scheme

Each function of the `GgRouteScheme` gets a node of your tree and answers one
question about it. All of them have a default:

| Function           | Question                               | Default   |
| ------------------ | -------------------------------------- | --------- |
| `roleOf`           | A route, a region or neither?          | a route   |
| `segmentOf`        | What is the node called in the URI?    | its key   |
| `isPage`           | Does it have a page of its own?        | yes       |
| `isLayer`          | Does it lie over the page before?      | no        |
| `defaultChildOf`   | Which child is opened with a node      | the first |
|                    | that has no page?                      |           |
| `addsHistoryEntry` | Does moving in the region add an entry | yes       |
|                    | to the history?                        |           |

- Return `GgRouteRole.none` from `roleOf` for a node that is no route, e.g. a
  button on a page. Everything below such a node is no route either.
  `navigateToTree` opens the next route above it.
- A segment must not contain a `/`.

### Regions

A region is a node whose children have an active path of their own, independent
of everything next to it. Return `GgRouteRole.region` from `roleOf` to make a
node one. The main path stays the path of the URI, every other region becomes a
query parameter:

~~~txt
/articles?category=shoes/running&filter=size
~~~

- `node.regions` returns the root nodes of the regions hanging on a node. Each
  of them can be handed to a `GgRouteOutlet` or navigated with `navigateTo`.
- `region.owner` is the node a region hangs on, `region.regionName` the name of
  its query parameter.
- `root.activeRegions` lists the root node and the root nodes of all regions
  that are visible and open, from the outside to the inside.
- A region keeps its position while it is not visible.
- A region that `isLayer` returns true for may be closed. `region.close()`
  closes it, navigating within it opens it again. `region.isOpen` tells which
  is the case. All other regions show their default route as soon as they
  become visible.
- A region that is a layer can have a page of its own: return true for it from
  `isPage`. Navigate to the region itself to open it there, e.g. with
  `region.navigateTo('.')`. The URI names it with an empty value, like
  `/articles?settings=`.
- A closed region remembers where it was closed. `region.navigateTo('_LAST_')`
  opens it there again, also after the state was saved and restored. The first
  time it opens the default child, or its own page when there is none.
- `addsHistoryEntry` decides whether moving within a region adds an entry to
  the history of the browser. Otherwise the current entry is replaced, as it
  is when a parameter changes. All changes of one frame make one entry.

The regions that are active at the same time and the parameters of their staged
nodes need different names. When a name is used twice, the error `GRC008512` is
reported, and only the first one is part of the URI.

### Layers and transitions

`GgRouteOutlet` shows the pages of a region. A page that replaces another one
slides to the side, in the direction the user goes. A node for which `isLayer`
returns true lies over the page it was opened from. It slides in from the
bottom, and back when it is closed. The pages behind keep their state.

A layer may also lie beside a page instead of below it in the tree. The page
then stands still until the layer covers it, and leaves the screen while the
layer is open. It is there again as soon as the layer is closed, and the layer
slides out over it.

~~~dart
GgRouteOutlet(
  node: settings, // The root node of a region. Default: the main region
  builder: (context, node) => buildPage(node.tree),
  layerTransition: GgRouteOutlet.slideFromTop,
  onMovingChange: (isMoving) => debugPrint('Pages move: $isMoving'),
);
~~~

- Use `pageTransition` and `layerTransition` to define transitions of your
  own. They are told which page comes, which one goes and in which direction.
  `GgRouteOutlet.slideToSide`, `slideFromBottom` and `slideFromTop` are ready
  to use.
- What lies below a layer is out of use: it takes no touches, has no focus
  and is not read out. `coversBelow` returns false for the pages of a layer
  that leave it in use, e.g. a panel that covers a part of the screen only.
- `onMovingChange` is called with `true` when transitions start and with
  `false` when all of them have come to rest. It is not called while widgets
  are built. What comes up then is told when the frame is done.
- `region.layers` returns what an outlet shows: one `GgRouteLayer` per layer,
  the lowest first, each with the node it `start`s with and the node whose
  `page` is shown on it.

### The position as a URI

~~~dart
final uri = root.uri; // /articles?category=shoes/running&filter=size
root.navigateToUri(Uri.parse('/check-out/payment'));
root.applyUriParams(Uri.parse('/?zoom=2')); // Only sets parameters
~~~

`GgRouterDelegate` uses these to keep the browser in line with the tree. With a
given tree

- parameters that have their initial value are left out of the URI, and
  parameters a URI does not name are set back to it,
- a region that may be closed is closed when the URI does not name it. All
  other regions stay where they are,
- a start URI that only has a query, like `/?filter=size`, is a position: the
  main region shows its root.

### The position is data

The staged child and the parameters of a node are stored in the data of the
tree under the key `route`. So `tree.toJson()` contains the position, and a
change made to the tree moves the router. Only the router should write this key.

### When the tree changes

- A node that is removed takes its routes with it. When it was staged, the
  position goes back to the next page there is.
- A node that is put to another place of the tree keeps its data, but gets new
  route nodes. The ones handed out before are disposed.
- The router observes its own data only. Call `root.refresh()` after you have
  changed data the `GgRouteScheme` reads, e.g. the role or the name of a node.
  It leads the position back to a page and fires `onChange` where something
  has changed.

## More stuff

### Save and restore route state

`GgRouter` constructor offers a `saveState` and `restorState` callback:

- `saveState` will be called with a JSON string when the route state changes.
- `restoreState` will be called at the very first beginning and allows you
  to restore a previously defined state.

A state that cannot be read is reported to the error handler of the root node.
The app then starts with the default route.

### Rebuild widget on route changes

If you want to rebuild a widget each time the active route is changing,
use `GgRouteChangeBuilder`.

~~~dart
int buildNumber;

final widget = GgRouter.root(
        child: GgRouteChangeBuilder(
            key: key, builder: (_) => Text('${buildNumber++}')),
        node: rootNode,
      );
~~~

### Add semantic labels to routes

The `semanticLabels` constructor parameter of `GgRouter` allows you to specify a
semantic label for each route:

~~~dart
@override
 GgRouter(

  // ...

  semanticLabels: {
    'sports':         'Navigate to sports page',
    'transportation': 'Navigate to transportations page',
    'places':         'Navigate to places page',
  }
);
~~~

To retrieve the semantic label for a given route, use `GgRouter`'s the
`semanticLabelForPath(...)` property:

~~~dart
final semanticLabel = GgRouter.of(context).semanticLabelForPath(route);
~~~

By doing so, you can now assign semantic labels to buttons that perform route
operations.

If you need to specify a semantic label for a child router in advance, you
can use `GgRouter.of(context).setSemanticLabelForPath(path, label)`.

### Error handling

If you open a URI in the browser that is not defined using `GgRouter(...)`, an
error is thrown. To handle that error, assign an error handler to
`GgRouter.of(context).node.errorHandler = (error){/* Handle Error**/}`.

On a [given tree](#navigate-on-a-given-tree) the error handler is also told
about

- a route the tree does not have (`GRC008510`). No route is created,
- a value of the URI a parameter cannot read (`GRC008511`),
- a name that two active regions or parameters use in the URI (`GRC008512`).

## Example

An example demonstrating all of the features above can be found in `example/main.dart`.

## Features and bugs

Please file feature requests and bugs at [GitHub](https://github.com/inlavigo/gg_router).
