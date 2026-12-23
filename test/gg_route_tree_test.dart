// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gg_json/gg_json.dart';
import 'package:gg_router/gg_router.dart';
import 'package:gg_tree/gg_tree.dart';

import 'given_tree.dart';

void main() {
  late Tree<Json> tree;
  late GgRouteTreeNode root;
  late List<GgRouteTreeNodeError> errors;

  Tree<Json> at(String path) => tree.childByPath(path);

  List<String> position() => [
    for (final region in root.activeRegions)
      '${region.regionName}: ${region.stagedChildPath}',
  ];

  setUp(() {
    tree = givenTree();
    errors = [];
    root = GgRouteTreeNode.fromTree(tree, scheme: givenScheme);
    root.errorHandler = errors.add;
  });

  tearDown(() => root.dispose());

  group('changes of the tree', () {
    test('made to the position from outside are followed', () {
      fakeAsync((fake) {
        // Streams stay in the zone they are created in
        root = GgRouteTreeNode.fromTree(tree, scheme: givenScheme);
        root.navigateTo('/wizard/step-one');
        fake.flushMicrotasks();

        final staged = <String?>[];
        var changes = 0;
        root
            .child('wizard')!
            .stagedChildDidChange
            .listen((e) => staged.add(e?.name));
        root.onChange.listen((_) => changes++);

        at('wizard').set('./#route/active', 'stepTwo');
        fake.flushMicrotasks();

        expect(staged, ['step-two']);
        expect(changes, greaterThan(0));
        expect(root.stagedChildPath, 'wizard/step-two');
      });
    });

    test('at nodes not visited yet are reported to the nodes above', () {
      fakeAsync((fake) {
        var changes = 0;
        root.onChange.listen((_) => changes++);
        at('editor/tab').set('./#route/active', 'colors', extend: true);
        fake.flushMicrotasks();
        expect(changes, 1);
      });
    });

    test('that are no routing data are ignored', () {
      fakeAsync((fake) {
        root.navigateTo('/editor');
        fake.flushMicrotasks();
        var changes = 0;
        root.onChange.listen((_) => changes++);
        at('editor').set('./#title', 'x', extend: true);
        fake.flushMicrotasks();
        expect(changes, 0);
      });
    });

    test('that add or move nodes are reported', () {
      fakeAsync((fake) {
        var changes = 0;
        root.onChange.listen((_) => changes++);

        at('wizard').addChildren([node('stepFour')]);
        fake.flushMicrotasks();
        expect(changes, 1);
        expect(root.child('wizard')!.child('step-four'), isNotNull);

        at('wizard').insertChild(0, at('wizard/stepFour'));
        fake.flushMicrotasks();
        expect(changes, 2);
      });
    });

    test('that add a node take over the position it brings along', () {
      final dialog = node(
        'dialog',
        data: {
          'route': {'active': 'second'},
        },
        children: [node('first'), node('second')],
      );
      at('wizard').addChildren([dialog]);
      root.navigateTo('/wizard/dialog/_LAST_');
      expect(root.stagedChildPath, 'wizard/dialog/second');
    });

    test('that add the node the position names stage it', () {
      at('wizard/stepTwo').set('./#route/active', 'extra', extend: true);
      root.navigateTo('/wizard/step-two/_LAST_');
      expect(root.stagedChildPath, 'wizard/step-two');

      at('wizard/stepTwo').addChildren([node('extra')]);
      expect(root.stagedChildPath, 'wizard/step-two/extra');
    });

    test('that remove the staged node lead to the next one there is', () {
      root.navigateTo('/editor');
      final item = root.child('editor')!.regions.first;
      item.navigateTo('/a/b');
      final b = item.child('a')!.child('b')!;

      at('editor/item/a/b').parent = null;
      expect(b.isDisposed, isTrue);
      expect(item.stagedChildPath, 'a');

      at('editor/item/a').parent = null;
      expect(item.stagedChildPath, 'c');
    });

    test('that remove the staged node lead back to a page', () {
      root.navigateTo('/wizard/step-one');
      at('wizard/stepOne').parent = null;

      // The wizard has no page of its own. So its next step is shown.
      expect(root.stagedChildPath, 'wizard/step-two');
      expect(root.layers.single.page.path, '/wizard/step-two');
      expect(root.uri.toString(), '/wizard/step-two');

      at('wizard').parent = null;
      expect(root.stagedChildPath, '');
      expect(root.layers.single.page, same(root));
      expect(errors, isEmpty);
    });

    test('that move a node to another place keep its position', () {
      root.navigateToTree(at('editor/item/a/b'));
      final editor = root.child('editor')!;

      at('wizard').addChildren([at('editor')]);
      expect(editor.isDisposed, isTrue);
      expect(position(), ['_ROOT_: ']);

      // The node has got new route nodes, but its regions are where they were
      root.navigateTo('/wizard/editor');
      expect(root.child('wizard')!.child('editor'), isNot(same(editor)));
      expect(position(), [
        '_ROOT_: wizard/editor',
        'item: a/b',
        'tab: general',
      ]);
    });

    test('that rename the staged node are followed', () {
      root.navigateTo('/wizard/step-two');
      at('wizard/stepTwo').key = 'renamed';
      expect(root.stagedChildPath, 'wizard/renamed');
      expect(root.child('wizard')!.stagedChild!.isStaged, isTrue);
    });

    test('that rename a node into the one the position names stage it', () {
      at('wizard/stepTwo').set('./#route/active', 'extra', extend: true);
      root.navigateTo('/wizard/step-two/_LAST_');
      expect(root.stagedChildPath, 'wizard/step-two');

      at('wizard/stepTwo/options').key = 'extra';
      expect(root.stagedChildPath, 'wizard/step-two/extra');
    });

    test('that rename and remove a node at once are followed', () {
      root.navigateTo('/wizard/step-two');
      final stepTwo = at('wizard/stepTwo');

      // What a listener changes is reported later, one change after the
      // other. The node is gone already when its new key is reported.
      void renameAndRemove(TreeChange<Json> change) {
        tree.removeListener(renameAndRemove);
        stepTwo.key = 'renamed';
        stepTwo.parent = null;
      }

      tree.addListener(renameAndRemove);
      tree.set('./#title', 'x', extend: true);
      expect(root.stagedChildPath, 'wizard/step-one');
    });

    group('that give the key of the staged node to a sibling', () {
      late Tree<Json> list;
      late Tree<Json> staged;

      // Siblings with the same key are numbered: item0, item1, item2
      setUp(() {
        list = node(
          'list',
          children: [node('item'), node('item'), node('item')],
        );
        root.dispose();
        root = GgRouteTreeNode.fromTree(list);
        root.navigateTo('/item1');
        staged = list.children.elementAt(1);
      });

      void expectStaged(String key) {
        expect(staged.key, key);
        expect(root.stagedChild!.tree, same(staged));
        expect(root.stagedChildPath, key);
        expect(list.data['route'], {'staged': true, 'active': key});
      }

      test('follow the node when a sibling is put before it', () {
        list.insertChild(0, node('item'));
        expectStaged('item2');
      });

      test('follow the node when a sibling before it gets its key', () {
        list.insertChild(0, node('other'));
        expectStaged('item1');
        list.children.first.key = 'item';
        expectStaged('item2');
      });

      test('tell nobody that the staged node has changed', () {
        fakeAsync((fake) {
          root = GgRouteTreeNode.fromTree(list);
          final changes = <GgRouteTreeNode?>[];
          root.stagedChildDidChange.listen(changes.add);
          list.insertChild(0, node('item'));
          fake.flushMicrotasks();
          expect(changes, isEmpty);
          expectStaged('item2');
        });
      });
    });

    test('that concern the root itself are none of the router', () {
      root.navigateTo('/wizard/step-two');
      tree.key = 'other';
      final host = Tree<Json>(key: 'host', data: {}, children: [tree]);
      expect(root.stagedChildPath, 'wizard/step-two');
      tree.parent = null;
      expect(host.children, isEmpty);
      expect(root.stagedChildPath, 'wizard/step-two');
      expect(root.isDisposed, isFalse);
    });
  });

  group('a node that means nothing to the router', () {
    late Tree<Json> inner;

    setUp(() {
      inner = node('inner', children: [node('deep')]);
      tree = node(
        'app',
        children: [
          node('home'),
          node(
            'group',
            data: {'role': 'none'},
            children: [
              inner,
              node('side', data: {'role': 'region'}, children: [node('x')]),
            ],
          ),
        ],
      );
      root.dispose();
      root = GgRouteTreeNode.fromTree(tree, scheme: GgRouteScheme.example());
      root.errorHandler = errors.add;
      root.navigateTo('/home');
    });

    test('hides the routes and regions below it', () {
      expect(root.children.map((e) => e.name), ['home']);
      expect(root.regions, isEmpty);
      expect(root.child('inner'), isNull);
    });

    for (final target in ['group', 'group/inner', 'group/inner/deep']) {
      test('leads to the route above when $target is to be shown', () {
        root.navigateToTree(at(target));
        expect(position(), ['_ROOT_: ']);
        expect(tree.data['route'], {'staged': true});
        expect(errors, isEmpty);
      });
    }

    test('is not opened as the default child', () {
      tree = node(
        'flow',
        data: {'isPage': false, 'defaultChild': 'group'},
        children: [
          node('group', data: {'role': 'none'}),
          node('first'),
        ],
      );
      final flow = GgRouteTreeNode.fromTree(
        tree,
        scheme: GgRouteScheme.example(),
      );
      flow.navigateTo('/');
      expect(flow.stagedChildPath, 'first');
      flow.dispose();
    });
  });

  group('route data nobody can read', () {
    test('count as absent and are replaced', () {
      tree.set<Object>('./#route', 'rubbish', extend: true);
      at('wizard').set<Object>('./#route', {
        'active': 5,
        'label': 7,
        'params': 'none',
      }, extend: true);

      final wizard = root.child('wizard')!;
      expect(root.isStaged, isFalse);
      expect(root.stagedChild, isNull);
      expect(wizard.stagedChild, isNull);
      expect(wizard.semanticLabel, 'wizard');
      expect(wizard.findOrCreateParam<int>(name: 'zoom', seed: 1).value, 1);
      expect(jsonDecode(root.json), {
        'wizard': {'zoom': 1},
      });

      root.navigateTo('/wizard/step-two');
      expect(root.stagedChildPath, 'wizard/step-two');
      expect(tree.data['route'], {'staged': true, 'active': 'wizard'});
      expect(at('wizard').data['route'], {
        'active': 'stepTwo',
        'label': 7,
        'params': {'zoom': 1},
      });
    });
  });

  group('a growing tree', () {
    test('can still be used after its root was disposed', () {
      fakeAsync((fake) {
        final root = GgRouteTreeNode.newRoot()..navigateTo('/a/b');
        root.dispose();
        expect(root.children, isEmpty);

        root.navigateTo('/x/y');
        expect(root.stagedChildPath, 'x/y');
        expect(root.isStaged, isTrue);
        expect(root.findOrCreateChild('z').path, '/z');
        expect(root.children.map((e) => e.name), ['x', 'z']);
        expect(jsonDecode(root.json), {
          '__stagedChild': 'x',
          'x': {'__stagedChild': 'y', 'y': <String, dynamic>{}},
          'z': <String, dynamic>{},
        });

        // The nodes created afterwards tell what happens to them
        final staged = <bool>[];
        root.child('x')!.onIsStaged.listen(staged.add);
        root.navigateTo('/z');
        fake.flushMicrotasks();
        expect(staged, [false]);

        root.child('x')!.dispose();
        expect(root.children.map((e) => e.name), ['z']);
      });
    });

    test('stages a node created with the name of the staged one', () {
      final root = GgRouteTreeNode.newRoot()..navigateTo('/a/b');
      final other = GgRouteTreeNode(name: 'a', parent: root);
      expect(root.stagedChild, same(other));
      expect(root.stagedChildPath, 'a');
      root.dispose();
    });
  });
}
