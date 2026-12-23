// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gg_json/gg_json.dart';
import 'package:gg_router/gg_router.dart';
import 'package:gg_tree/gg_tree.dart';
import 'package:material_ui/material_ui.dart';

import 'given_tree.dart';

void main() {
  group('GgRouterDelegate', () {
    // .........................................................................
    late GgRouterDelegate routerDelegate;
    late GgRouteInformationParser routeInformationParser;
    late GgRouterCore router;

    const exampleData =
        '{"routeB":{"b": 1234}, "${GgRouteTreeNode.stagedChildJsonKey}":"routeB"}';

    // .........................................................................
    setUp(
      WidgetTester tester, {
      Function(String state)? saveState,
      Future<String?> Function()? restoreState,
    }) async {
      GgRouteParams Function(BuildContext context) builder(
        Map<String, GgRouteParam> params,
      ) => (BuildContext context) {
        router = GgRouter.of(context);
        return GgRouteParams(
          child: Container(key: const ValueKey('content')),
          params: params,
        );
      };

      final paramsA = GgRouteParam(seed: 5);
      final paramsB = GgRouteParam(seed: 6);

      final widget = GgRouter(
        {
          'routeA': builder({'a': paramsA}),
          'routeB': builder({'b': paramsB}),
          'routeC': builder({
            'c': GgRouteParam(seed: 7),
            'd': GgRouteParam(seed: 8),
          }),
        },
        defaultRoute: 'routeA',
        key: const ValueKey('router'),
      );
      routeInformationParser = GgRouteInformationParser();
      routerDelegate = GgRouterDelegate(
        child: widget,
        saveState: saveState,
        restoreState: restoreState,
      );
      final app = MaterialApp.router(
        routeInformationParser: routeInformationParser,
        routerDelegate: routerDelegate,
      );
      await tester.pumpWidget(app);
    }

    // .........................................................................
    tearDown(WidgetTester tester) async {
      await tester.pumpAndSettle();
    }

    // .........................................................................
    testWidgets('should take "root" as root node when not null', (
      WidgetTester tester,
    ) async {
      final root = GgRouteTreeNode.newRoot();
      final delegate = GgRouterDelegate(child: Container(), root: root);
      expect(delegate.root, root);
    });

    // .........................................................................
    testWidgets(
      'should apply "defaultRoute" when a root node is given and the staged child is "/"',
      (WidgetTester tester) async {
        final root = GgRouteTreeNode.newRoot();
        expect(root.stagedChildPath, '');
        final delegate = GgRouterDelegate(
          child: Container(),
          root: root,
          defaultRoute: 'hello',
        );
        expect(delegate.root, root);
        expect(root.stagedChild!.path, '/hello');
      },
    );

    // .........................................................................
    testWidgets(
      'should not apply "defaultRoute" when a root node is given and the staged child is "/something"',
      (WidgetTester tester) async {
        final root = GgRouteTreeNode.newRoot();
        root.navigateTo('/something');
        expect(root.stagedChildPath, 'something');
        final delegate = GgRouterDelegate(
          child: Container(),
          root: root,
          defaultRoute: 'hello',
        );
        expect(delegate.root, root);
        expect(root.stagedChild!.path, '/something');
      },
    );

    // .........................................................................
    testWidgets('should work correctly', (WidgetTester tester) async {
      await setUp(tester);

      // ...........................................
      // should inform when the visible route changes
      bool routeDidChange = false;
      routerDelegate.addListener(() => routeDidChange = true);
      await tester.pumpAndSettle();
      expect(routeDidChange, false);
      routeDidChange = false;

      router.navigateTo('/routeB');
      await tester.pumpAndSettle();
      routeDidChange = true;

      // ........................................................
      // Set an initial route configuration with a null location.
      // => no routing should happen
      var result = routerDelegate.setInitialRoutePath(
        RouteInformation(uri: Uri.parse('')),
      );
      expect(result, isInstanceOf<Future<void>>());
      await result;

      // ........................................................
      // Navigate to the root route. This should also lead to no navigation.
      // The app will navigate to the last saved state.
      result = routerDelegate.setInitialRoutePath(
        RouteInformation(uri: Uri.parse('/')),
      );
      expect(result, isInstanceOf<Future<void>>());
      await result;

      // ...........................................
      // Should provide the RouteInformation for the currently set path
      result = routerDelegate.setInitialRoutePath(
        RouteInformation(uri: Uri.parse('/routeC')),
      );
      await tester.pumpAndSettle();
      expect(
        routerDelegate.currentConfiguration.uri.toString(),
        'routeC?c=7&d=8',
      );
      expect(router.node.root.stagedChildPath, 'routeC');

      // ....................................................
      // Should apply RouteInformation to the route node tree
      await routerDelegate.setNewRoutePath(
        RouteInformation(uri: Uri.parse('/routeA')),
      );
      expect(router.node.root.stagedChildPath, 'routeA');
      expect(routerDelegate.currentConfiguration.uri.toString(), 'routeA?a=5');
      await tester.pumpAndSettle();

      // ..............................
      // Should also write query params
      await routerDelegate.setNewRoutePath(
        RouteInformation(uri: Uri.parse('/routeA?a=123')),
      );
      router.node.param('a')!.value = 6;

      // ..............................
      // Should write unknown parameters to uriParams
      await routerDelegate.setNewRoutePath(
        RouteInformation(uri: Uri.parse('/routeA?unknown=456')),
      );
      expect(router.node.uriParamForName('unknown'), '456');

      // ............................................
      // Should write changes of a param to the route
      router.node.param('a')!.value = 6;
      await tester.pumpAndSettle();
      expect(routerDelegate.currentConfiguration.uri.toString(), 'routeA?a=6');

      // .....................................
      // Should throw if a URL contains errors
      expect(
        () => RouteInformation(uri: Uri.parse(' \$d\$30:!!')),
        throwsException,
      );

      await tester.pumpAndSettle();
      expect(routerDelegate.currentConfiguration.uri.toString(), 'routeA?a=6');

      await tearDown(tester);
    });

    // .........................................................................
    testWidgets('should load the data given by restoreState callback', (
      WidgetTester tester,
    ) async {
      await setUp(tester, restoreState: () => SynchronousFuture(exampleData));
      expect(routerDelegate.root.stagedChildPath, 'routeB');
      expect(
        routerDelegate.root.findOrCreateChild('routeB').param('b')?.value,
        1234,
      );
    });

    // .........................................................................
    testWidgets(
      'should save the route state automatically when a save callback is given',
      (WidgetTester tester) async {
        String? savedData;

        // Setup delegate with a saveState callback
        await setUp(tester, saveState: (state) => savedData = state);
        await tester.pumpAndSettle();
        savedData = null;

        // Change the route. The new route state should be saved automatically.
        routerDelegate.root.navigateTo('routeB');
        await tester.pumpAndSettle();
        expect(
          savedData,
          contains('"${GgRouteTreeNode.stagedChildJsonKey}":"routeB"'),
        );
      },
    );

    // .........................................................................
    testWidgets('should show an empty container until data is loaded', (
      WidgetTester tester,
    ) async {
      // Setup a completer yielding last saved state
      final loadData = Completer<String?>();

      // Start application.
      await setUp(tester, restoreState: () => loadData.future);

      // Until completer has not completed, a loading
      // screen should be shown.
      var loadingScreen = find.byKey(
        const ValueKey('RouterDelegateLoadingScreen'),
      );
      expect(loadingScreen, findsOneWidget);
      var content = find.byKey(const ValueKey('content'));
      expect(content, findsNothing);

      await tester.pumpAndSettle();

      // Now lets complete the loading
      loadData.complete(exampleData);
      await tester.pumpAndSettle();
      loadingScreen = find.byKey(const ValueKey('RouterDelegateLoadingScreen'));
      expect(loadingScreen, findsNothing);
      content = find.byKey(const ValueKey('content'));
      expect(content, findsOneWidget);
    });

    // #########################################################################
    group('semantics widget', () {
      // ..........................................
      // Define a sample widget with two containers
      final widget = Stack(
        children: [
          Positioned(
            left: 0,
            child: Semantics(
              label: 'Hello',
              child: Container(width: 100, height: 100),
            ),
          ),
          Positioned(
            right: 0,
            child: Semantics(
              label: 'World',
              child: Container(width: 100, height: 100),
            ),
          ),
        ],
      );

      // .......................................................................
      testWidgets(
        'when instantiated without GgRouter, semantic widgets should work correctly',
        (WidgetTester tester) async {
          await tester.pumpWidget(MaterialApp(home: widget));
          expect(find.bySemanticsLabel('Hello'), findsOneWidget);
          expect(find.bySemanticsLabel('World'), findsOneWidget);
        },
      );

      // .......................................................................
      testWidgets(
        'when instantiated within an overlay, semantic widgets should work too',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            GgRouter.root(
              node: GgRouteTreeNode(name: '_ROOT_'),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Overlay(
                  initialEntries: [
                    OverlayEntry(
                      builder: (context) {
                        return widget;
                      },
                    ),
                  ],
                ),
              ),
            ),
          );

          expect(find.bySemanticsLabel('Hello'), findsOneWidget);
          expect(find.bySemanticsLabel('World'), findsOneWidget);
        },
      );

      // .......................................................................
      testWidgets(
        'when instantiated within a RouterDelegate, semantic widgets should work too',
        (WidgetTester tester) async {
          // ..............................
          final routerDelegate = GgRouterDelegate(child: widget);

          await tester.pumpWidget(
            MaterialApp.router(
              routeInformationParser: GgRouteInformationParser(),
              routerDelegate: routerDelegate,
            ),
          );

          expect(find.bySemanticsLabel('Hello'), findsOneWidget);
          expect(find.bySemanticsLabel('World'), findsOneWidget);
        },
      );
    });

    // .........................................................................
    test('dispose', () {
      final delegate = GgRouterDelegate(child: Container());
      delegate.dispose();
    });
  });

  group('GgRouterDelegate in a given tree', () {
    late Tree<Json> tree;
    late GgRouteTreeNode root;

    /// Streams stay in the zone they are created in. So the root is created
    /// within the test and not in setUp.
    void testGiven(String name, Future<void> Function(WidgetTester) body) =>
        testWidgets(name, (tester) async {
          tree = givenTree();
          root = GgRouteTreeNode.fromTree(tree, scheme: givenScheme);
          await body(tester);
        });

    late List<String> reports;

    setUp(() {
      reports = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.navigation, (call) async {
            if (call.method == 'routeInformationUpdated') {
              final args = call.arguments as Map;
              final kind = args['replace'] == true ? 'replace' : 'add';
              reports.add('$kind ${args['uri']}');
            }
            return null;
          });
    });

    Future<GgRouterDelegate> start(
      WidgetTester tester, {
      String uri = '/',
      GgRouteTreeNode? node,
      String? defaultRoute,
      void Function(String state)? saveState,
      Future<String?> Function()? restoreState,
    }) async {
      final delegate = GgRouterDelegate(
        root: node ?? root,
        defaultRoute: defaultRoute,
        saveState: saveState,
        restoreState: restoreState,
        child: const SizedBox(key: ValueKey('app')),
      );
      await tester.pumpWidget(
        MaterialApp.router(
          routerDelegate: delegate,
          routeInformationParser: GgRouteInformationParser(),
          routeInformationProvider: PlatformRouteInformationProvider(
            initialRouteInformation: RouteInformation(uri: Uri.parse(uri)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return delegate;
    }

    /// Acts as if the browser went to another entry of its history
    Future<void> goToEntry(WidgetTester tester, String location) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/navigation',
        const JSONMethodCodec().encodeMethodCall(
          MethodCall('pushRouteInformation', {
            'location': location,
            'state': null,
          }),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    testGiven('starts with the root or the default route', (tester) async {
      final delegate = await start(tester);
      expect(delegate.currentConfiguration.uri.toString(), '/');
    });

    testGiven('starts with a given default route', (tester) async {
      final delegate = await start(tester, defaultRoute: '/wizard');
      expect(delegate.currentConfiguration.uri.toString(), '/wizard/step-one');
    });

    testGiven('opens a deep link that only has a query', (tester) async {
      final delegate = await start(tester, uri: '/?settings=about');
      expect(delegate.currentConfiguration.uri.toString(), '/?settings=about');
    });

    testGiven('replaces the entry of a deep link it completes', (tester) async {
      await start(tester, uri: '/wizard');
      expect(reports.toSet(), {'replace /wizard/step-one'});
    });

    testGiven('adds no entry when it is started without a URI', (tester) async {
      await start(tester);
      expect(reports.toSet(), {'replace /'});
    });

    testGiven('shows the position the browser goes back to', (tester) async {
      final delegate = await start(tester, uri: '/wizard/step-one');
      reports.clear();
      root.navigateTo('/wizard/step-two');
      await tester.pumpAndSettle();
      await goToEntry(tester, '/wizard/step-one');
      expect(delegate.currentConfiguration.uri.toString(), '/wizard/step-one');
      expect(reports, ['add /wizard/step-two', 'replace /wizard/step-one']);
    });

    testGiven('replaces an entry it completes to the position shown already', (
      tester,
    ) async {
      final wizard = node(
        'wizard',
        data: {'isPage': false},
        children: [node('one'), node('two')],
      );
      final root = GgRouteTreeNode.fromTree(
        node('app', children: [node('home'), wizard]),
        scheme: GgRouteScheme.example(),
      );
      final delegate = await start(tester, node: root, uri: '/wizard/one');
      reports.clear();

      // The wizard has no page. So the entry stands for its first step, and
      // going back from there must not lead to it again.
      await goToEntry(tester, '/wizard');
      expect(delegate.currentConfiguration.uri.toString(), '/wizard/one');
      expect(reports, ['replace /wizard/one']);
    });

    testGiven('adds an entry for a region that keeps a history', (
      tester,
    ) async {
      await start(tester, uri: '/editor?item=a&tab=general');
      reports.clear();
      root.activeRegions.last.navigateTo('/colors');
      await tester.pumpAndSettle();
      expect(reports, ['add /editor?item=a&tab=colors']);
    });

    testGiven('replaces the entry for a region without a history', (
      tester,
    ) async {
      await start(tester, uri: '/editor?item=a&tab=general');
      reports.clear();
      root.activeRegions[1].navigateTo('/c');
      await tester.pumpAndSettle();
      expect(reports, ['replace /editor?item=c&tab=general']);
    });

    for (final (keepsHistory, kind) in [(true, 'add'), (false, 'replace')]) {
      testGiven('reports "$kind" when a region is opened at its own page and '
          'closed', (tester) async {
        final root = GgRouteTreeNode.fromTree(
          treeWithOverlay(data: {'keepsHistory': keepsHistory}),
          scheme: GgRouteScheme.example(),
        );
        final delegate = await start(tester, node: root, uri: '/home');
        reports.clear();

        root.regions.single.navigateTo('.');
        await tester.pumpAndSettle();
        root.regions.single.close();
        await tester.pumpAndSettle();
        expect(reports, ['$kind /home?settings=', '$kind /home']);

        // An entry of the browser opens it again
        await goToEntry(tester, '/home?settings=');
        expect(root.regions.single.isOpen, isTrue);
        expect('${delegate.currentConfiguration.uri}', '/home?settings=');
      });
    }

    testGiven('replaces the entry when a parameter changes', (tester) async {
      final query = root.findOrCreateParam<String>(name: 'q', seed: '');
      await start(tester, uri: '/editor?item=a&tab=general');
      reports.clear();
      query.value = 'x';
      await tester.pumpAndSettle();
      expect(reports, ['replace /editor?item=a&tab=general&q=x']);
    });

    for (final parameterFirst in [true, false]) {
      final order = parameterFirst ? 'before' : 'after';
      testGiven('adds an entry when a parameter changes $order the position '
          'within one frame', (tester) async {
        final query = root.findOrCreateParam<String>(name: 'q', seed: '');
        await start(tester, uri: '/wizard/step-one');
        reports.clear();

        final changes = [
          () => query.value = 'x',
          () => root.navigateTo('/wizard/step-two'),
        ];
        for (final change in parameterFirst ? changes : changes.reversed) {
          change();
          await tester.idle();
        }

        await tester.pumpAndSettle();
        expect(reports, ['add /wizard/step-two?q=x']);
      });
    }

    testGiven('adds no entry for a position that is left within the frame', (
      tester,
    ) async {
      await start(tester, uri: '/wizard/step-one');
      reports.clear();
      root.navigateTo('/wizard/step-two');
      await tester.idle();
      root.navigateTo('/wizard/step-one');
      await tester.pumpAndSettle();
      expect(reports, ['replace /wizard/step-one']);
    });

    testGiven('reports nothing after it was disposed', (tester) async {
      final delegate = await start(tester, uri: '/wizard/step-one');
      var notifications = 0;
      delegate.addListener(() => notifications++);

      // The change is to be reported with the next frame
      root.navigateTo('/wizard/step-two');
      await tester.idle();
      delegate.dispose();
      await tester.pumpAndSettle();
      expect(notifications, 0);
      expect(tester.takeException(), isNull);
    });

    testGiven('tells its listeners when the router is gone', (tester) async {
      final delegate = await start(tester, uri: '/wizard/step-one');
      var notifications = 0;
      delegate.addListener(() => notifications++);
      reports.clear();

      // The change is to be reported with the next frame. The router is
      // removed before.
      root.navigateTo('/wizard/step-two');
      await tester.idle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(notifications, 1);
      expect(reports, isEmpty);
      delegate.dispose();
    });

    testGiven('saves a state that names the nodes with a position only', (
      tester,
    ) async {
      final states = <String>[];
      await start(tester, uri: '/wizard/step-one', saveState: states.add);
      root.navigateTo('/wizard/step-two');
      await tester.pumpAndSettle();
      expect(
        states.last,
        '{"__stagedChild":"wizard","wizard":{"__stagedChild":"step-two"}}',
      );
    });

    testGiven('does not put a state together when nobody saves it', (
      tester,
    ) async {
      // A parameter without a text cannot be a part of a saved state
      root.findOrCreateParam<Object>(name: 'any', seed: const Object());
      await start(tester, uri: '/wizard/step-one');
      root.navigateTo('/wizard/step-two');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testGiven('starts with the default route when the saved state cannot be '
        'read', (tester) async {
      final errors = <String>[];
      root.errorHandler = (error) => errors.add(error.id);
      final delegate = await start(
        tester,
        defaultRoute: '/wizard',
        restoreState: () async => 'no state',
      );

      expect(errors, ['GRC008475']);
      expect(find.byKey(const ValueKey('app')), findsOneWidget);
      expect(delegate.currentConfiguration.uri.toString(), '/wizard/step-one');
    });

    testGiven('starts when the saved state cannot be loaded', (tester) async {
      final uncaught = <Object>[];
      late GgRouterDelegate delegate;
      runZonedGuarded(
        () => delegate = GgRouterDelegate(
          root: root,
          restoreState: () => Future.error(StateError('gone')),
          child: const SizedBox(key: ValueKey('app')),
        ),
        (error, _) => uncaught.add(error),
      );

      await tester.pumpWidget(
        MaterialApp.router(
          routerDelegate: delegate,
          routeInformationParser: GgRouteInformationParser(),
        ),
      );
      await tester.pumpAndSettle();
      expect(uncaught.single, isStateError);
      expect(find.byKey(const ValueKey('app')), findsOneWidget);
    });
  });

  group('GgRouterDelegate with a growing tree', () {
    testWidgets('applies the query of a start URI without a path', (
      tester,
    ) async {
      final node = GgRouteTreeNode.newRoot();
      final c = node.findOrCreateParam<int>(name: 'c', seed: 1);
      final delegate = GgRouterDelegate(
        root: node,
        defaultRoute: '/home',
        child: const SizedBox(),
      );
      await delegate.setInitialRoutePath(
        RouteInformation(uri: Uri.parse('/?c=5')),
      );
      expect(c.value, 5);
      expect(node.stagedChildPath, 'home');
      delegate.dispose();
    });

    testWidgets('starts with the default route when the saved state cannot '
        'be read', (tester) async {
      final errors = <String>[];
      final delegate = GgRouterDelegate(
        defaultRoute: '/home',
        restoreState: () async => '[1, 2]',
        child: const SizedBox(key: ValueKey('app')),
      );
      delegate.root.errorHandler = (error) => errors.add(error.id);

      await tester.pumpWidget(
        MaterialApp.router(
          routerDelegate: delegate,
          routeInformationParser: GgRouteInformationParser(),
        ),
      );
      await tester.pumpAndSettle();

      expect(errors, ['GRC008476']);
      expect(find.byKey(const ValueKey('app')), findsOneWidget);
      expect(delegate.root.stagedChildPath, 'home');
    });
  });
}
