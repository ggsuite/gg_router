// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'package:flutter_test/flutter_test.dart';
import 'package:gg_json/gg_json.dart';
import 'package:gg_router/gg_router.dart';
import 'package:gg_tree/gg_tree.dart';

void main() {
  group('GgRouteScheme', () {
    group('constructor', () {
      test('by default takes every node as a route with a page', () {
        const scheme = GgRouteScheme();
        final node = Tree<Json>(key: 'someKey', data: {});

        expect(scheme.roleOf(node), GgRouteRole.route);
        expect(scheme.segmentOf(node), 'someKey');
        expect(scheme.isPage(node), isTrue);
        expect(scheme.isLayer(node), isFalse);
        expect(scheme.defaultChildOf(node), isNull);
        expect(scheme.addsHistoryEntry(node), isTrue);
      });
    });

    group('example()', () {
      Tree<Json> node(Json data, {List<Tree<Json>> children = const []}) =>
          Tree<Json>(key: 'someKey', data: data, children: children);

      test('reads what the nodes say about themselves', () {
        final scheme = GgRouteScheme.example();
        final second = Tree<Json>(key: 'second', data: {});
        final flow = node(
          {'defaultChild': 'second'},
          children: [
            Tree<Json>(key: 'first', data: {}),
            second,
          ],
        );

        expect(
          [
            for (final role in ['region', 'none', 'route', null])
              scheme.roleOf(node({'role': role})),
          ],
          [
            GgRouteRole.region,
            GgRouteRole.none,
            GgRouteRole.route,
            GgRouteRole.route,
          ],
        );
        expect(scheme.segmentOf(node({})), 'some-key');
        expect(scheme.isPage(node({})), isTrue);
        expect(scheme.isPage(node({'isPage': false})), isFalse);
        expect(scheme.isPage(node({'role': 'region'})), isFalse);
        expect(scheme.isPage(node({'role': 'region', 'isPage': true})), isTrue);
        expect(scheme.isLayer(node({})), isFalse);
        expect(scheme.isLayer(node({'isLayer': true})), isTrue);
        expect(scheme.defaultChildOf(flow), same(second));
        expect(scheme.defaultChildOf(node({})), isNull);
        expect(scheme.addsHistoryEntry(node({})), isTrue);
        expect(scheme.addsHistoryEntry(node({'keepsHistory': false})), isFalse);
      });

      test('takes the functions it is given', () {
        final other = node({});
        final scheme = GgRouteScheme.example(
          roleOf: (_) => GgRouteRole.none,
          segmentOf: (_) => 'segment',
          isPage: (_) => false,
          isLayer: (_) => true,
          defaultChildOf: (_) => other,
          addsHistoryEntry: (_) => false,
        );
        final any = node({});

        expect(scheme.roleOf(any), GgRouteRole.none);
        expect(scheme.segmentOf(any), 'segment');
        expect(scheme.isPage(any), isFalse);
        expect(scheme.isLayer(any), isTrue);
        expect(scheme.defaultChildOf(any), same(other));
        expect(scheme.addsHistoryEntry(any), isFalse);
      });
    });

    group('kebabCase(key)', () {
      for (final (key, segment) in [
        ('userSettings', 'user-settings'),
        ('Home', 'home'),
        ('item2', 'item2'),
        ('aBC', 'a-b-c'),
      ]) {
        test('converts $key into $segment', () {
          expect(GgRouteScheme.kebabCase(key), segment);
        });
      }
    });
  });
}
