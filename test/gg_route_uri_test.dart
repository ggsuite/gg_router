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

class _Color {
  const _Color(this.name);
  final String name;

  @override
  String toString() => 'Color($name)';
}

void main() {
  late Tree<Json> tree;
  late GgRouteTreeNode root;
  late List<String> errors;

  setUp(() {
    tree = givenTree();
    errors = [];
    root = GgRouteTreeNode.fromTree(tree, scheme: givenScheme)
      ..errorHandler = (error) => errors.add('$error');
  });

  void open(String uri) => root.navigateToUri(Uri.parse(uri));

  group('GgRouteUri with a given tree', () {
    group('uri', () {
      test('has the main region as path and the others as query', () {
        root.navigateToTree(tree.childByPath('editor/item/a/b'));
        root.navigateToTree(tree.childByPath('settings/language'));
        expect(
          root.uri.toString(),
          '/editor?settings=language&item=a/b&tab=general',
        );
      });

      test('contains parameters that differ from their initial value', () {
        root.navigateTo('/wizard/step-one');
        final query = root.findOrCreateParam<String>(name: 'q', seed: '');
        root.findOrCreateParam<int>(name: 'zoom', seed: 1);
        expect(root.uri.toString(), '/wizard/step-one');

        query.value = 'größe & form';
        expect(root.uri.queryParameters, {'q': 'größe & form'});
        expect(root.uri.toString(), isNot(contains(' ')));
      });
    });

    group('navigateToUri(uri)', () {
      for (final uri in [
        '/wizard/step-two/options',
        '/',
        '/editor?item=a/b&tab=colors',
        '/editor?settings=about&item=c&tab=general',
      ]) {
        test('restores $uri', () {
          open(uri);
          expect(root.uri.toString(), uri);
          expect(errors, isEmpty);
        });
      }

      test('closes layers that are not named', () {
        open('/editor?settings=about');
        open('/editor');
        expect(root.uri.toString(), '/editor?item=a&tab=general');
      });

      test('leaves other regions where they are', () {
        open('/editor?item=a/b&tab=colors');
        open('/editor?tab=general');
        expect(root.uri.toString(), '/editor?item=a/b&tab=general');
      });

      test('follows a path as far as it exists and reports the rest', () {
        open('/editor?item=a/x/y&tab=colors');
        expect(root.uri.toString(), '/editor?item=a&tab=colors');
        expect(errors, ['Error GRC008510: Route "/a" has no child named "x".']);
      });

      test('sets, resets and remembers parameters', () {
        final zoom = root.findOrCreateParam<int>(name: 'zoom', seed: 1);

        open('/editor?zoom=3&later=x');
        expect(zoom.value, 3);
        expect(
          root.findOrCreateParam<String>(name: 'later', seed: '').value,
          'x',
        );

        open('/editor');
        expect(zoom.value, 1);
      });

      test('gives remembered parameters to the nodes of a region', () {
        open('/editor?size=9');
        final general = root.activeRegions.last.stagedChild!;
        expect(general.findOrCreateParam<int>(name: 'size', seed: 1).value, 9);
      });

      test('reports parameters that are invalid', () {
        final zoom = root.findOrCreateParam<int>(name: 'zoom', seed: 1);
        open('/editor?zoom=big');
        expect(zoom.value, 1);
        expect(errors.single, contains('The URI parameter "zoom" is invalid'));
      });
    });

    group('names used twice', () {
      const clash = 'Error GRC008512: The name';

      test('by a region and a parameter stand for the region', () {
        final tab = root.findOrCreateParam<String>(name: 'tab', seed: '');
        expect(errors, isEmpty);

        open('/editor?item=a&tab=colors');
        expect(errors, [startsWith('$clash "tab" is used more than once')]);

        // The parameter is no part of the URI. So it is neither written
        // nor read.
        tab.value = 'x';
        expect(root.uri.toString(), '/editor?item=a&tab=colors');
        open('/editor?item=c&tab=general');
        expect(root.uri.toString(), '/editor?item=c&tab=general');
        expect(tab.value, 'x');
        expect(errors, hasLength(1));
      });

      test('by two active regions stand for the first one', () {
        final tree = node(
          'app',
          children: [
            node(
              'side',
              data: {'role': 'region'},
              children: [node('p'), node('q')],
            ),
            node(
              'home',
              children: [
                node(
                  'side',
                  data: {'role': 'region'},
                  children: [node('x'), node('y')],
                ),
              ],
            ),
          ],
        );
        final root = GgRouteTreeNode.fromTree(
          tree,
          scheme: GgRouteScheme.example(),
        )..errorHandler = (error) => errors.add('$error');

        root.navigateTo('/home');
        expect(errors, [startsWith('$clash "side" is used more than once')]);
        expect(root.uri.toString(), '/home?side=p');

        root.navigateToUri(Uri.parse('/home?side=q'));
        expect(root.uri.toString(), '/home?side=q');
        expect(root.child('home')!.regions.single.stagedChildPath, 'x');

        // A clash is reported once, and again when it comes up again
        expect(errors, hasLength(1));
        root.navigateTo('/');
        root.navigateTo('/home');
        expect(errors, hasLength(2));
      });

      test('by parameters of two regions stand for the first one', () {
        open('/editor');
        final [_, item, tab] = root.activeRegions;
        final first = item.stagedChild!.findOrCreateParam<int>(
          name: 'zoom',
          seed: 1,
        );
        final second = tab.stagedChild!.findOrCreateParam<int>(
          name: 'zoom',
          seed: 1,
        );
        expect(errors, [startsWith('$clash "zoom" is used more than once')]);

        first.value = 2;
        second.value = 3;
        expect(root.uri.toString(), '/editor?item=a&tab=general&zoom=2');

        open('/editor?item=a&tab=general&zoom=5');
        expect(first.value, 5);
        expect(second.value, 3);
      });
    });
  });

  group('GgRouteUri with a growing tree', () {
    late GgRouteTreeNode root;

    setUp(() => root = GgRouteTreeNode.newRoot());

    test('contains all parameters and restores them', () {
      root.findOrCreateParam<int>(name: 'c', seed: 7);
      root.navigateToUri(Uri.parse('/a/b?c=8'));
      expect(root.uri.toString(), 'a/b?c=8');
      root.navigateToUri(Uri.parse('/a'));
      expect(root.uri.toString(), 'a?c=8');
    });

    test('throws when a value cannot be read, as it always did', () {
      root.errorHandler = (error) => errors.add('$error');
      final c = root.findOrCreateParam<int>(name: 'c', seed: 1);
      final d = root.findOrCreateParam<int>(name: 'd', seed: 1);

      expect(
        () => root.navigateToUri(Uri.parse('/a/b?c=x&d=5&later=7')),
        throwsFormatException,
      );

      // The path is applied. What follows the value is not.
      expect(root.stagedChildPath, 'a/b');
      expect([c.value, d.value], [1, 1]);
      expect(root.uriParams, isEmpty);
      expect(errors, isEmpty);
    });

    test('throws when the name of a route is invalid, as it always did', () {
      root.errorHandler = (error) => errors.add('$error');
      expect(
        () => root.navigateToUri(Uri.parse('/a/b%20c')),
        throwsA(
          isA<GgRouteTreeNodeError>().having((e) => e.id, 'id', 'GRC008502'),
        ),
      );
      expect(errors, isEmpty);
    });

    test('uses the text a parameter has', () {
      root.findOrCreateParam<_Color>(
        name: 'color',
        seed: const _Color('red'),
        stringify: (color) => color.name,
      );
      root.findOrCreateParam<_Color>(name: 'other', seed: const _Color('blue'));
      expect(root.uri.queryParameters, {
        'color': 'red',
        'other': 'Color(blue)',
      });
    });
  });

  group('applyUriParams(uri)', () {
    test('sets parameters without moving', () {
      final root = GgRouteTreeNode.newRoot()..navigateTo('/a');
      final zoom = root.findOrCreateParam<int>(name: 'zoom', seed: 1);
      root.applyUriParams(Uri.parse('/?zoom=4'));
      expect(zoom.value, 4);
      expect(root.stagedChildPath, 'a');
    });

    test('reports a value that cannot be read in a given tree', () {
      root.navigateTo('/wizard/step-one');
      final zoom = root.findOrCreateParam<int>(name: 'zoom', seed: 1);
      root.applyUriParams(Uri.parse('/?zoom=x'));
      expect(zoom.value, 1);
      expect(root.stagedChildPath, 'wizard/step-one');
      expect(errors.single, contains('The URI parameter "zoom" is invalid'));
    });

    test('throws a value that cannot be read in a growing tree', () {
      final root = GgRouteTreeNode.newRoot()
        ..errorHandler = (error) => errors.add('$error');
      root.findOrCreateParam<int>(name: 'zoom', seed: 1);
      expect(
        () => root.applyUriParams(Uri.parse('/?zoom=x')),
        throwsFormatException,
      );
      expect(errors, isEmpty);
    });
  });

  group('GgRouteUri of a region with a page of its own', () {
    late GgRouteTreeNode root;
    late GgRouteTreeNode settings;

    setUp(() {
      root = GgRouteTreeNode.fromTree(
        treeWithOverlay(),
        scheme: GgRouteScheme.example(),
      )..navigateTo('/home');
      settings = root.regions.single;
    });

    test('names the region with an empty value', () {
      settings.navigateTo('.');
      expect('${root.uri}', '/home?settings=');
      settings.navigateTo('/about');
      expect('${root.uri}', '/home?settings=about');
      settings.close();
      expect('${root.uri}', '/home');
    });

    for (final uri in ['/garden?settings=', '/garden?settings']) {
      test('$uri opens the region at its page', () {
        root.navigateToUri(Uri.parse(uri));
        expect(settings.isOpen, isTrue);
        expect(settings.stagedChild, isNull);
        expect('${root.uri}', '/garden?settings=');
      });
    }

    test('leads from a child back to the page', () {
      settings.navigateTo('/about');
      root.navigateToUri(Uri.parse('/home?settings='));
      expect('${root.uri}', '/home?settings=');
    });

    test('closes the region when it is not named', () {
      settings.navigateTo('.');
      root.navigateToUri(Uri.parse('/home'));
      expect(settings.isOpen, isFalse);
    });
  });
}
