// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'package:gg_json/gg_json.dart';
import 'package:gg_router/gg_router.dart';
import 'package:gg_tree/gg_tree.dart';

/// Creates a node of the given tree
Tree<Json> node(
  String key, {
  String kind = 'page',
  List<Tree<Json>> children = const [],
  Json data = const {},
}) => Tree<Json>(key: key, data: {'kind': kind, ...data}, children: children);

/// A tree with routes, regions and layers:
///
/// - `editor` has the regions `item` and `tab`
/// - `wizard` has steps, the second one opens layers
/// - `settings` is a region that lies over everything
Tree<Json> givenTree() => node(
  'app',
  children: [
    node(
      'editor',
      children: [
        node(
          'item',
          kind: 'region',
          data: {'isSelection': true},
          children: [
            node('a', children: [node('b')]),
            node('c'),
          ],
        ),
        node(
          'tab',
          kind: 'region',
          children: [
            node('general'),
            node('colors', children: [node('red', kind: 'element')]),
          ],
        ),
      ],
    ),
    node(
      'wizard',
      kind: 'flow',
      children: [
        node('stepOne'),
        node(
          'stepTwo',
          children: [
            node('options', data: {'isLayer': true}),
            node(
              'assistant',
              kind: 'flow',
              data: {'isLayer': true, 'start': 'second'},
              children: [node('first'), node('second')],
            ),
          ],
        ),
        node('stepThree'),
      ],
    ),
    node(
      'settings',
      kind: 'region',
      data: {'isLayer': true},
      children: [node('language'), node('about')],
    ),
  ],
);

/// Reads the data of [givenTree]
final givenScheme = GgRouteScheme(
  roleOf: (node) => switch (node.data['kind']) {
    'region' => GgRouteRole.region,
    'element' => GgRouteRole.none,
    _ => GgRouteRole.route,
  },
  segmentOf: (node) => GgRouteScheme.kebabCase(node.key),
  isPage: (node) => node.data['kind'] == 'page',
  isLayer: (node) => node.data['isLayer'] == true,
  defaultChildOf: (node) {
    final start = node.data['start'] as String?;
    return start == null ? null : node.childByKey(start);
  },
  addsHistoryEntry: (region) => region.data['isSelection'] != true,
);

/// A tree whose region `settings` lies over the content and has a page of its
/// own. Read it with [GgRouteScheme.example].
Tree<Json> treeWithOverlay({Json data = const {}}) => node(
  'app',
  children: [
    node('home'),
    node('garden'),
    node(
      'settings',
      data: {'role': 'region', 'isLayer': true, 'isPage': true, ...data},
      children: [
        node('about'),
        node('language', children: [node('german'), node('english')]),
      ],
    ),
  ],
);
