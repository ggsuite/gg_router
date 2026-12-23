// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'package:flutter_test/flutter_test.dart';
import 'package:gg_json/gg_json.dart';
import 'package:gg_router/gg_router.dart';
import 'package:gg_tree/gg_tree.dart';

import 'given_tree.dart';

void main() {
  late Tree<Json> tree;
  late GgRouteTreeNode root;
  late List<GgRouteTreeNodeError> errors;

  setUp(() {
    tree = givenTree();
    errors = [];
    root = GgRouteTreeNode.fromTree(tree, scheme: givenScheme);
    root.errorHandler = errors.add;
  });

  tearDown(() => root.dispose());

  group('params', () {
    test('are stored in the tree', () {
      final zoom = root.findOrCreateParam<int>(name: 'zoom', seed: 1);
      expect(tree.data['route'], {
        'params': {'zoom': 1},
      });
      zoom.value = 5;
      expect(tree.get<int>('./#route/params/zoom'), 5);
    });

    test('take the value over that is stored already', () {
      tree.set('./#route/params/zoom', 7, extend: true);
      expect(root.findOrCreateParam<int>(name: 'zoom', seed: 1).value, 7);
    });

    test('follow changes of the tree', () {
      final zoom = root.findOrCreateParam<int>(name: 'zoom', seed: 1);
      final text = root.findOrCreateParam<String>(name: 'text', seed: 'a');
      tree.set('./#route/params/zoom', 3);
      expect(zoom.value, 3);
      expect(text.value, 'a');
      tree.remove('./#route/params/zoom');
      expect(zoom.value, 1);
    });

    test('without a JSON value stay out of the tree', () {
      final any = root.findOrCreateParam<Object?>(name: 'any', seed: null);
      any.value = Object();
      expect(tree.data['route'], isNull);
      expect(any.value, isNotNull);
    });

    test('must not have the name of a region', () {
      expect(
        () => root.findOrCreateParam<int>(name: 'settings', seed: 1),
        throwsA(isA<GgRouteTreeNodeError>()),
      );
    });

    test('replace what is stored in their place in another type', () {
      tree.set<Object>('./#route/params', 'none', extend: true);
      final zoom = root.findOrCreateParam<int>(name: 'zoom', seed: 1);
      expect(zoom.value, 1);
      expect(tree.data['route'], {
        'params': {'zoom': 1},
      });

      // A text that can be read is taken over and stored as a number
      tree.set<Json>('./#route/params', {'zoom': '7'});
      expect(zoom.value, 7);
      expect(tree.get<int>('./#route/params/zoom'), 7);
    });

    test('take a stored value that does not fit as absent', () {
      final zoom = root.findOrCreateParam<int>(name: 'zoom', seed: 1);
      zoom.value = 5;
      tree.set<Json>('./#route/params', {'zoom': true});
      expect(zoom.value, 1);
      expect(tree.get<int>('./#route/params/zoom'), 1);
    });

    test('of type double take every stored number', () {
      tree.set('./#route/params/ratio', 2, extend: true);
      final ratio = root.findOrCreateParam<double>(name: 'ratio', seed: 1.5);
      expect(ratio.value, 2.0);

      tree.set<Json>('./#route/params', {'ratio': 3});
      expect(ratio.value, 3.0);
    });

    test('can be set to a value that is not equal to itself', () {
      final ratio = root.findOrCreateParam<double>(name: 'ratio', seed: 1.5);
      ratio.value = double.nan;
      expect(ratio.value, isNaN);
      expect(tree.get<double>('./#route/params/ratio'), isNaN);

      // Other parameters are written, and nothing is reported in between
      final zoom = root.findOrCreateParam<int>(name: 'zoom', seed: 1);
      zoom.value = 2;
      expect(ratio.value, isNaN);

      ratio.value = 2.5;
      expect(tree.data['route'], {
        'params': {'ratio': 2.5, 'zoom': 2},
      });
    });
  });
}
