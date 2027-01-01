// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gg_json/gg_json.dart';
import 'package:gg_router/gg_router.dart';
import 'package:gg_tree/gg_tree.dart';

import 'given_tree.dart';

/// A page that counts how often its state was created
class _Page extends StatefulWidget {
  const _Page(this.node);
  final GgRouteTreeNode node;
  static final created = <String>[];

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  int taps = 0;

  @override
  void initState() {
    super.initState();
    _Page.created.add(widget.node.path);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => taps++),
    child: SizedBox.expand(
      child: Text('${GgRouter.of(context).routePath} $taps'),
    ),
  );
}

/// An owner that rebuilds itself whenever it is told that something moves
class _Owner extends StatefulWidget {
  const _Owner({required this.node, required this.duration});
  final GgRouteTreeNode node;
  final Duration duration;

  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> {
  bool isMoving = false;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        GgRouteOutlet(
          node: widget.node,
          duration: widget.duration,
          onMovingChange: (isMoving) {
            setState(() => this.isMoving = isMoving);
          },
          builder: (context, node) => const SizedBox(),
        ),
        Text(isMoving ? 'moving' : 'at rest'),
      ],
    ),
  );
}

void main() {
  const width = 800.0;
  const height = 600.0;
  const duration = Duration(milliseconds: 100);

  late Tree<Json> tree;
  late GgRouteTreeNode root;
  late List<bool> moving;

  /// Streams stay in the zone they are created in. So the root is created
  /// within the test and not in setUp.
  void testOutlet(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        tree = givenTree();
        root = GgRouteTreeNode.fromTree(tree, scheme: givenScheme);
        moving = [];
        _Page.created.clear();
        await body(tester);
      });

  Widget outlet({
    GgRouteTreeNode? node,
    GgRoutePageBuilder? builder,
    GgRouteTransitionBuilder layerTransition = GgRouteOutlet.slideFromBottom,
    Curve curve = Curves.linear,
  }) => Directionality(
    textDirection: TextDirection.ltr,
    child: GgRouter.root(
      node: root,
      child: GgRouteOutlet(
        node: node,
        duration: duration,
        curve: curve,
        layerTransition: layerTransition,
        onMovingChange: moving.add,
        builder: builder ?? (context, node) => _Page(node),
      ),
    ),
  );

  Offset offsetOf(WidgetTester tester, String text) =>
      tester.getTopLeft(find.textContaining(text));

  /// Navigates and starts the transition
  Future<void> go(WidgetTester tester, void Function() navigate) async {
    navigate();
    await tester.pump();
    await tester.pump();
  }

  Future<void> half(WidgetTester tester) => tester.pump(duration ~/ 2);

  group('GgRouteOutlet', () {
    testOutlet('shows the staged page without a transition at first', (
      tester,
    ) async {
      root.navigateTo('/wizard/step-one');
      await tester.pumpWidget(outlet());
      expect(offsetOf(tester, '/wizard/step-one'), Offset.zero);
      expect(moving, isEmpty);
    });

    testOutlet('slides forward to a later page and back again', (tester) async {
      root.navigateTo('/wizard/step-one');
      await tester.pumpWidget(outlet());

      await go(tester, () => root.navigateTo('/wizard/step-two'));
      await half(tester);
      expect(offsetOf(tester, 'step-one').dx, closeTo(-width / 2, 1));
      expect(offsetOf(tester, 'step-two').dx, closeTo(width / 2, 1));
      await tester.pumpAndSettle();
      expect(find.textContaining('step-one'), findsNothing);
      expect(offsetOf(tester, 'step-two'), Offset.zero);

      await go(tester, () => root.navigateTo('/wizard/step-one'));
      await half(tester);
      expect(offsetOf(tester, 'step-one').dx, closeTo(-width / 2, 1));
      expect(offsetOf(tester, 'step-two').dx, closeTo(width / 2, 1));
      await tester.pumpAndSettle();
      expect(find.textContaining('step-two'), findsNothing);
      expect(moving, [true, false, true, false]);
    });

    testOutlet('turns around when the user does', (tester) async {
      root.navigateTo('/wizard/step-one');
      await tester.pumpWidget(outlet());
      await go(tester, () => root.navigateTo('/wizard/step-two'));
      await half(tester);
      await go(tester, () => root.navigateTo('/wizard/step-one'));

      // Both pages go back the way they came, at once
      await tester.pump(duration ~/ 4);
      expect(offsetOf(tester, 'step-one').dx, closeTo(-width / 4, 1));
      expect(offsetOf(tester, 'step-two').dx, closeTo(width * 3 / 4, 1));

      await tester.pumpAndSettle();
      expect(offsetOf(tester, 'step-one'), Offset.zero);
      expect(find.textContaining('step-two'), findsNothing);
      expect(_Page.created, ['/wizard/step-one', '/wizard/step-two']);
      expect(moving, [true, false]);
    });

    testOutlet('turns around again and again', (tester) async {
      root.navigateTo('/wizard/step-one');
      await tester.pumpWidget(outlet());
      await go(tester, () => root.navigateTo('/wizard/step-two'));
      await half(tester);
      await go(tester, () => root.navigateTo('/wizard/step-one'));
      await tester.pump(duration ~/ 4);
      await go(tester, () => root.navigateTo('/wizard/step-two'));

      // The page that was sent back comes again from where it is
      await tester.pump(duration ~/ 4);
      expect(offsetOf(tester, 'step-one').dx, closeTo(-width / 2, 1));
      expect(offsetOf(tester, 'step-two').dx, closeTo(width / 2, 1));

      await tester.pumpAndSettle();
      expect(offsetOf(tester, 'step-two'), Offset.zero);
      expect(find.textContaining('step-one'), findsNothing);
      expect(_Page.created, ['/wizard/step-one', '/wizard/step-two']);
      expect(moving, [true, false]);
    });

    testOutlet('lets a page go on that is passed in a hurry', (tester) async {
      root.navigateTo('/wizard/step-one');
      await tester.pumpWidget(outlet());
      await go(tester, () => root.navigateTo('/wizard/step-two'));
      await half(tester);
      await go(tester, () => root.navigateTo('/wizard/step-three'));

      // The second page has not arrived, but it leaves to the other side
      await tester.pump(duration ~/ 4);
      expect(offsetOf(tester, 'step-two').dx, closeTo(0, 1));
      expect(offsetOf(tester, 'step-three').dx, closeTo(width * 3 / 4, 1));
      await tester.pumpAndSettle();
      expect(offsetOf(tester, 'step-three'), Offset.zero);
      expect(moving, [true, false]);
    });

    testOutlet('reports when all pages rest after going to and fro', (
      tester,
    ) async {
      Future<void> goTo(String step, {required int after}) async {
        await tester.pump(duration * (after / 100));
        await go(tester, () => root.navigateTo('/wizard/$step'));
      }

      root.navigateTo('/wizard/step-one');
      await tester.pumpWidget(outlet());
      await goTo('step-two', after: 0);
      await goTo('step-three', after: 10);
      await goTo('step-one', after: 50);
      await goTo('step-two', after: 40);
      expect(moving, [true]);

      // The page that comes back is the last one to rest. Small steps let
      // every transition end in a frame of its own.
      await tester.pumpAndSettle(duration ~/ 20);
      expect(offsetOf(tester, 'step-two'), Offset.zero);
      expect(find.byType(_Page), findsOneWidget);
      expect(moving, [true, false]);
    });

    testOutlet('slides a layer over the page and back', (tester) async {
      root.navigateTo('/wizard/step-two');
      await tester.pumpWidget(outlet());

      await go(tester, () => root.navigateTo('/wizard/step-two/options'));
      await half(tester);
      expect(offsetOf(tester, 'options').dy, closeTo(height / 2, 1));
      expect(offsetOf(tester, '/wizard/step-two 0'), Offset.zero);
      await tester.pumpAndSettle();
      expect(offsetOf(tester, 'options'), Offset.zero);

      await go(tester, () => root.navigateTo('/wizard/step-two'));
      await half(tester);
      expect(offsetOf(tester, 'options').dy, closeTo(height / 2, 1));
      await tester.pumpAndSettle();
      expect(find.textContaining('options'), findsNothing);
      expect(moving, [true, false, true, false]);
    });

    testOutlet('opens a layer again that is just being closed', (tester) async {
      root.navigateTo('/wizard/step-two/options');
      await tester.pumpWidget(outlet());
      await go(tester, () => root.navigateTo('/wizard/step-two'));
      await half(tester);
      await go(tester, () => root.navigateTo('/wizard/step-two/options'));
      await tester.pumpAndSettle();
      expect(offsetOf(tester, 'options'), Offset.zero);
      expect(_Page.created, hasLength(2));
    });

    testOutlet('puts a new layer over the one it replaces', (tester) async {
      root.navigateTo('/wizard/step-two/options');
      await tester.pumpWidget(outlet());
      await go(
        tester,
        () => root.navigateTo('/wizard/step-two/assistant/first'),
      );
      await half(tester);
      final texts = tester.widgetList<Text>(find.byType(Text));
      expect(texts.map((e) => e.data!.split(' ').first.split('/').last), [
        'step-two',
        'options',
        'first',
      ]);

      // Meanwhile another change comes in
      await go(tester, () => root.navigateTo('/wizard/step-two'));
      await tester.pumpAndSettle();
      expect(find.byType(Text), findsOneWidget);
    });

    testOutlet('slides the pages on a layer to the side', (tester) async {
      root.navigateTo('/wizard/step-two/assistant/first');
      await tester.pumpWidget(outlet());
      await go(
        tester,
        () => root.navigateTo('/wizard/step-two/assistant/second'),
      );
      await half(tester);
      expect(offsetOf(tester, 'second'), const Offset(width / 2, 0));
      expect(offsetOf(tester, '/wizard/step-two 0'), Offset.zero);
      await tester.pumpAndSettle();
    });

    testOutlet('keeps the state of pages behind and of moving pages', (
      tester,
    ) async {
      root.navigateTo('/wizard/step-two');
      await tester.pumpWidget(outlet());
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      expect(find.text('/wizard/step-two 1'), findsOneWidget);

      await go(tester, () => root.navigateTo('/wizard/step-two/options'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      expect(find.text('/wizard/step-two/options 1'), findsOneWidget);

      await go(tester, () => root.navigateTo('/wizard/step-two'));
      await tester.pumpAndSettle();
      expect(find.text('/wizard/step-two 1'), findsOneWidget);
      expect(_Page.created, hasLength(2));
    });

    testOutlet('does nothing when the pages stay the same', (tester) async {
      root.navigateTo('/editor');
      await tester.pumpWidget(outlet());
      await go(
        tester,
        () => root.navigateToTree(tree.childByPath('editor/item/a/b')),
      );
      expect(tester.hasRunningAnimations, isFalse);
      expect(_Page.created, ['/editor']);
    });

    testOutlet('shows a region that can be closed', (tester) async {
      root.navigateTo('/');
      final settings = root.regions.single;
      await tester.pumpWidget(
        outlet(node: settings, layerTransition: GgRouteOutlet.slideFromTop),
      );
      expect(find.byType(Text), findsNothing);

      await go(tester, () => settings.navigateTo('/language'));
      await half(tester);
      expect(offsetOf(tester, '/language').dy, closeTo(-height / 2, 1));
      await tester.pumpAndSettle();

      await go(tester, settings.close);
      await tester.pumpAndSettle();
      expect(find.byType(Text), findsNothing);
    });

    testOutlet('rebuilds the pages when the builder changes', (tester) async {
      root.navigateTo('/editor');
      await tester.pumpWidget(outlet(builder: (_, _) => const Text('one')));
      await tester.pumpWidget(outlet(builder: (_, _) => const Text('two')));
      expect(find.text('two'), findsOneWidget);
    });

    testOutlet('shows another region when it gets another node', (
      tester,
    ) async {
      root.navigateTo('/editor');
      final [item, tab] = root.child('editor')!.regions.toList();
      await tester.pumpWidget(outlet(node: item));
      expect(find.text('/a 0'), findsOneWidget);
      await tester.pumpWidget(outlet(node: tab));
      expect(find.text('/a 0'), findsNothing);
      expect(find.text('/general 0'), findsOneWidget);
    });

    testOutlet('can be removed in the middle of a transition', (tester) async {
      root.navigateTo('/wizard/step-two');
      await tester.pumpWidget(outlet());
      await go(tester, () => root.navigateTo('/wizard/step-two/options'));
      await go(tester, () => root.navigateTo('/wizard/step-one'));
      await half(tester);
      expect(moving, [true]);

      await tester.pumpWidget(const SizedBox());
      expect(moving, [true, false]);
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(moving, [true, false]);
    });

    testOutlet('tells an owner that rebuilds itself after the frame', (
      tester,
    ) async {
      root.navigateTo('/editor');
      final [item, tab] = root.child('editor')!.regions.toList();
      await tester.pumpWidget(_Owner(node: item, duration: duration));
      await go(tester, () => item.navigateTo('/c'));
      expect(find.text('moving'), findsOneWidget);

      // The outlet gets another region while the owner is built
      await tester.pumpWidget(_Owner(node: tab, duration: duration));
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(find.text('at rest'), findsOneWidget);
    });

    testOutlet('keeps what lies below in use when a page covers nothing', (
      tester,
    ) async {
      Future<int> tapBelow({
        required String layer,
        required bool Function(GgRouteTreeNode) coversBelow,
      }) async {
        var taps = 0;
        root.navigateTo('/wizard/step-two/$layer');
        await tester.pumpWidget(
          Directionality(
            key: UniqueKey(),
            textDirection: TextDirection.ltr,
            child: GgRouteOutlet(
              node: root,
              duration: duration,
              coversBelow: coversBelow,
              builder: (_, node) => node.name == 'step-two'
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => taps++,
                    )
                  : const Align(
                      alignment: Alignment.topLeft,
                      child: SizedBox(width: 10, height: 10),
                    ),
            ),
          ),
        );
        await tester.tapAt(const Offset(400, 300));
        await tester.pump();
        return taps;
      }

      final byDefault = GgRouteOutlet(builder: (_, _) => const SizedBox());
      expect(
        await tapBelow(layer: 'options', coversBelow: byDefault.coversBelow),
        0,
      );

      // The page decides and not the layer. So a layer can cover what lies
      // below with one of its pages only.
      bool covers(GgRouteTreeNode page) => page.name == 'first';
      expect(await tapBelow(layer: 'options', coversBelow: covers), 1);
      expect(await tapBelow(layer: 'assistant/first', coversBelow: covers), 0);
      expect(await tapBelow(layer: 'assistant/second', coversBelow: covers), 1);
    });

    testOutlet('tells transitions where a page comes from and goes to', (
      tester,
    ) async {
      final transitions = <String>{};
      root.navigateTo('/wizard/step-one');
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GgRouteOutlet(
            node: root,
            builder: (_, node) => const SizedBox(),
            pageTransition: (_, t, child) {
              transitions.add(
                '${t.from?.name} > ${t.node.name} > ${t.to?.name}',
              );
              return child;
            },
          ),
        ),
      );
      await go(tester, () => root.navigateTo('/wizard/step-two'));
      await tester.pumpAndSettle();
      expect(transitions, {
        'null > step-one > null',
        'null > step-one > step-two',
        'step-one > step-two > null',
      });
    });
  });

  group('GgRouteTransition', () {
    test('example() is a page that has arrived and stays', () {
      final transition = GgRouteTransition.example();
      expect(transition.node.isRoot, isTrue);
      expect(transition.entering.value, 1);
      expect(transition.leaving.value, 0);
      expect(transition.from, isNull);
      expect(transition.to, isNull);
      expect(transition.entersForward, isTrue);
      expect(transition.leavesForward, isTrue);

      final node = GgRouteTreeNode.newRoot();
      final other = GgRouteTransition.example(
        node: node,
        entering: kAlwaysDismissedAnimation,
        leaving: kAlwaysCompleteAnimation,
        from: node,
        to: node,
        entersForward: false,
        leavesForward: false,
      );
      expect(other.node, same(node));
      expect(other.entering.value, 0);
      expect(other.leaving.value, 1);
      expect(other.from, same(node));
      expect(other.to, same(node));
      expect(other.entersForward, isFalse);
      expect(other.leavesForward, isFalse);
    });
  });

  group('GgRouteOutlet of a region with a page of its own', () {
    testOutlet('shows the page, a child and slides out when closed', (
      tester,
    ) async {
      root = GgRouteTreeNode.fromTree(
        treeWithOverlay(),
        scheme: GgRouteScheme.example(),
      )..navigateTo('/home');
      final settings = root.regions.single;
      final page = find.byWidgetPredicate(
        (e) => e is _Page && identical(e.node, settings),
      );
      final about = find.byWidgetPredicate(
        (e) => e is _Page && identical(e.node, settings.child('about')),
      );

      await tester.pumpWidget(outlet(node: settings));
      expect(find.byType(_Page), findsNothing);

      // The layer comes from the bottom
      settings.navigateTo('.');
      await tester.pump();
      await tester.pump();
      await tester.pump(duration ~/ 2);
      expect(tester.getTopLeft(page).dy, closeTo(height / 2, 1));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(page), Offset.zero);

      // A child comes from the right, the page returns from the left
      settings.navigateTo('/about');
      await tester.pump();
      await tester.pump();
      await tester.pump(duration ~/ 2);
      expect(tester.getTopLeft(about).dx, closeTo(width / 2, 1));
      expect(tester.getTopLeft(page).dx, closeTo(-width / 2, 1));
      await tester.pumpAndSettle();
      expect(page, findsNothing);

      settings.navigateTo('.');
      await tester.pump();
      await tester.pump();
      await tester.pump(duration ~/ 2);
      expect(tester.getTopLeft(page).dx, closeTo(-width / 2, 1));
      await tester.pumpAndSettle();
      expect(about, findsNothing);

      settings.close();
      await tester.pump();
      await tester.pump();
      await tester.pump(duration ~/ 2);
      expect(tester.getTopLeft(page).dy, closeTo(height / 2, 1));
      await tester.pumpAndSettle();
      expect(find.byType(_Page), findsNothing);
    });
  });

  group('GgRouteOutlet with layers beside a page', () {
    /// `settings` lies beside `home`, and `question` beside `first`. So a page
    /// is not below its layer in the tree, but is so for the user.
    void testLayers(String name, Future<void> Function(WidgetTester) body) =>
        testOutlet(name, (tester) async {
          root = GgRouteTreeNode.fromTree(
            node(
              'app',
              kind: 'flow',
              children: [
                node(
                  'home',
                  children: [
                    node(
                      'wizard',
                      kind: 'flow',
                      data: {'isLayer': true},
                      children: [
                        node('first'),
                        node('question', data: {'isLayer': true}),
                      ],
                    ),
                  ],
                ),
                node('settings', data: {'isLayer': true}),
              ],
            ),
            scheme: givenScheme,
          );
          await body(tester);
        });

    /// What is on the screen, the lowest first
    List<String> shown(WidgetTester tester) => [
      for (final page in tester.widgetList<_Page>(find.byType(_Page)))
        page.node.path,
    ];

    testLayers('uncovers the page again when a layer is closed', (
      tester,
    ) async {
      root.navigateTo('/home');
      await tester.pumpWidget(outlet());
      await go(tester, () => root.navigateTo('/settings'));
      await half(tester);
      expect(shown(tester), ['/home', '/settings']);
      expect(offsetOf(tester, '/home'), Offset.zero);
      expect(offsetOf(tester, '/settings').dy, closeTo(height / 2, 1));
      await tester.pumpAndSettle();
      expect(shown(tester), ['/settings']);

      await go(tester, () => root.navigateTo('/home'));
      await half(tester);
      expect(shown(tester), ['/home', '/settings']);
      expect(offsetOf(tester, '/home'), Offset.zero);
      expect(offsetOf(tester, '/settings').dy, closeTo(height / 2, 1));

      // The page can be used at once
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('/home 1'), findsOneWidget);
      expect(shown(tester), ['/home']);
      expect(moving, [true, false, true, false]);
    });

    testLayers('keeps the page below a layer that is opened again', (
      tester,
    ) async {
      root.navigateTo('/settings');
      await tester.pumpWidget(outlet());
      await go(tester, () => root.navigateTo('/home'));
      await half(tester);
      await go(tester, () => root.navigateTo('/settings'));
      await tester.pump(duration ~/ 4);
      expect(shown(tester), ['/home', '/settings']);
      expect(offsetOf(tester, '/settings').dy, closeTo(height / 4, 1));
      await tester.pumpAndSettle();
      expect(shown(tester), ['/settings']);
      expect(_Page.created, ['/settings', '/home']);
    });

    testLayers('keeps the page still when the user turns around', (
      tester,
    ) async {
      root.navigateTo('/home');
      await tester.pumpWidget(outlet());
      await go(tester, () => root.navigateTo('/settings'));
      await half(tester);
      await go(tester, () => root.navigateTo('/home'));
      await tester.pump(duration ~/ 4);
      expect(shown(tester), ['/home', '/settings']);
      expect(offsetOf(tester, '/home'), Offset.zero);
      expect(offsetOf(tester, '/settings').dy, closeTo(height * 3 / 4, 1));
      await tester.pumpAndSettle();
      expect(shown(tester), ['/home']);
      expect(_Page.created, ['/home', '/settings']);
      expect(moving, [true, false]);
    });

    testLayers('puts a layer that comes back between the others', (
      tester,
    ) async {
      root.navigateTo('/home/wizard/question');
      await tester.pumpWidget(outlet());
      expect(shown(tester), ['/home', '/home/wizard/question']);

      await go(tester, () => root.navigateTo('/home/wizard/first'));
      await half(tester);
      expect(shown(tester), [
        '/home',
        '/home/wizard/first',
        '/home/wizard/question',
      ]);
      expect(offsetOf(tester, '/home/wizard/first'), Offset.zero);
      await tester.pumpAndSettle();
      expect(shown(tester), ['/home', '/home/wizard/first']);
    });

    testLayers('closes a layer as fast as it opens it', (tester) async {
      root.navigateTo('/home');
      await tester.pumpWidget(outlet(curve: const Cubic(0.32, 0.72, 0, 1)));
      await go(tester, () => root.navigateTo('/settings'));
      await tester.pump(duration ~/ 4);
      final left = offsetOf(tester, '/settings').dy;
      expect(left, lessThan(height / 4));
      await tester.pumpAndSettle();

      await go(tester, () => root.navigateTo('/home'));
      await tester.pump(duration ~/ 4);
      expect(offsetOf(tester, '/settings').dy, closeTo(height - left, 1));
      await tester.pumpAndSettle();
    });
  });
}
