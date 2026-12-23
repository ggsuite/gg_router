// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'package:flutter_test/flutter_test.dart';
import 'package:gg_router/gg_router.dart';

import 'given_tree.dart';

void main() {
  late GgRouteTreeNode root;

  setUp(() {
    root = GgRouteTreeNode.fromTree(givenTree(), scheme: givenScheme);
  });

  GgRouteTreeNode node(String path) => root.nodeForPath(path);

  group('GgRouteLayer', () {
    test('example() is the lowest layer, showing the page of the root', () {
      final layer = GgRouteLayer.example();
      expect(layer.start.isRoot, isTrue);
      expect(layer.page, same(layer.start));
      expect('$layer', '/ -> /');

      final start = node('/wizard/step-two/assistant');
      final page = node('/wizard/step-two/assistant/first');
      expect(GgRouteLayer.example(start: start).page, same(start));
      expect(
        '${GgRouteLayer.example(start: start, page: page)}',
        '/wizard/step-two/assistant -> /wizard/step-two/assistant/first',
      );
    });
  });

  group('GgRouteLayers', () {
    group('layers', () {
      List<String> layers() => root.layers.map((e) => '$e').toList();

      test('is one layer with the deepest page', () {
        root.navigateTo('/');
        expect(layers(), ['/ -> /']);
        root.navigateTo('/editor');
        expect(layers(), ['/ -> /editor']);
      });

      test('has a further layer for a node that lies over its page', () {
        root.navigateTo('/wizard/step-two/options');
        expect(layers(), [
          '/ -> /wizard/step-two',
          '/wizard/step-two/options -> /wizard/step-two/options',
        ]);
      });

      test('shows the pages of a flow on the layer of the flow', () {
        root.navigateTo('/wizard/step-two/assistant/first');
        expect(layers(), [
          '/ -> /wizard/step-two',
          '/wizard/step-two/assistant -> /wizard/step-two/assistant/first',
        ]);
      });

      test('is empty for a closed region', () {
        final settings = root.regions.single;
        expect(settings.layers, isEmpty);
        settings.navigateTo('/about');
        expect(settings.layers.map((e) => '$e'), ['/ -> /about']);
      });
    });

    group('isAfter(other)', () {
      for (final (from, to, isForward) in [
        ('/wizard/step-one', '/wizard/step-two', true),
        ('/wizard/step-three', '/wizard/step-two', false),
        ('/', '/editor', true),
        ('/wizard/step-two/options', '/wizard/step-two', false),
        ('/editor', '/wizard/step-one', true),
        ('/editor', '/editor', false),
      ]) {
        test('is $isForward from $from to $to', () {
          expect(node(to).isAfter(node(from)), isForward);
        });
      }
    });

    test('orderInRegion is the way from the root of the region', () {
      expect(node('/').orderInRegion, isEmpty);
      expect(node('/wizard/step-two').orderInRegion, [1, 1]);
    });
  });

  group('GgRouteLayers of a region with a page of its own', () {
    test('has one layer while the region is open', () {
      final root = GgRouteTreeNode.fromTree(
        treeWithOverlay(),
        scheme: GgRouteScheme.example(),
      )..navigateTo('/');
      final settings = root.regions.single;
      expect(settings.layers, isEmpty);

      settings.navigateTo('.');
      expect(settings.layers.map((e) => '$e'), ['/ -> /']);
      expect(settings.layers.single.page, same(settings));

      settings.navigateTo('/about');
      expect(settings.layers.map((e) => '$e'), ['/ -> /about']);

      settings.close();
      expect(settings.layers, isEmpty);
    });
  });
}
