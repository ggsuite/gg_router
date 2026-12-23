// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'package:gg_json/gg_json.dart';
import 'package:gg_tree/gg_tree.dart';

// #############################################################################
/// What a node of a given tree is for the router
enum GgRouteRole {
  /// The node is a route: an alternative to its siblings
  route,

  /// The node is a region: its children have an active path of their own,
  /// independent of the routes and regions next to it
  region,

  /// The node means nothing to the router
  none,
}

// #############################################################################
/// Tells the router how to read a given tree.
///
/// The router knows nothing about the data of the tree. Each function gets a
/// node of the tree and answers one question about it.
///
/// The router asks whenever it needs an answer, but it is not told when an
/// answer changes: it only observes its own data in the tree. Call
/// [GgRouteTreeNode.refresh] after you have changed data the functions read.
class GgRouteScheme {
  /// Constructor
  /// - [roleOf] Is the node a route, a region or neither? Everything below a
  ///   node that is neither is no route or region either.
  /// - [segmentOf] The name of the node in the URI. It must not contain a
  ///   `/` and must be unique among the siblings. The name of a region is
  ///   the name of its query parameter: it must differ from the names of
  ///   all regions and parameters that are active at the same time.
  /// - [isPage] Does the node have a page of its own? A navigation to a node
  ///   without one goes on to its default child.
  /// - [isLayer] Does the node lie over the page it was opened from, instead
  ///   of replacing it? A region that is a layer may be closed, i.e. have no
  ///   active route at all. If it [isPage], it can be open at its own page.
  /// - [defaultChildOf] The child to be opened with a node that has no page.
  ///   Null takes the first one, and so does a node that is no route.
  /// - [addsHistoryEntry] Does moving within the region add an entry to the
  ///   history of the browser? Otherwise the current entry is replaced.
  const GgRouteScheme({
    this.roleOf = _isRoute,
    this.segmentOf = _keyOf,
    this.isPage = _always,
    this.isLayer = _never,
    this.defaultChildOf = _noChild,
    this.addsHistoryEntry = _always,
  });

  /// Creates an example scheme for tests and docs.
  ///
  /// It reads nodes that say in their data what they are:
  ///
  /// | Data           | Meaning                                         |
  /// | -------------- | ----------------------------------------------- |
  /// | `role`         | `region` or `none`. Everything else is a route. |
  /// | `isPage`       | False for a route without a page of its own,    |
  /// |                | true for a region that has one                  |
  /// | `isLayer`      | True for a node lying over the page before      |
  /// | `defaultChild` | The key of the child to be opened first         |
  /// | `keepsHistory` | False for a region adding no history entries    |
  ///
  /// The name of a node is its key in kebab case.
  factory GgRouteScheme.example({
    GgRouteRole Function(Tree<Json> node)? roleOf,
    String Function(Tree<Json> node)? segmentOf,
    bool Function(Tree<Json> node)? isPage,
    bool Function(Tree<Json> node)? isLayer,
    Tree<Json>? Function(Tree<Json> node)? defaultChildOf,
    bool Function(Tree<Json> region)? addsHistoryEntry,
  }) => GgRouteScheme(
    roleOf: roleOf ?? _exampleRoleOf,
    segmentOf: segmentOf ?? _exampleSegmentOf,
    isPage: isPage ?? _exampleIsPage,
    isLayer: isLayer ?? (node) => node.data['isLayer'] == true,
    defaultChildOf: defaultChildOf ?? _exampleDefaultChildOf,
    addsHistoryEntry:
        addsHistoryEntry ?? (region) => region.data['keepsHistory'] != false,
  );

  /// Is the node a route, a region or neither? Everything below a node that
  /// is neither is no route or region either.
  final GgRouteRole Function(Tree<Json> node) roleOf;

  /// The name of the node in the URI.
  ///
  /// It must not contain a `/`, because the path of a region is written
  /// into one query parameter and split at `/` when it is read.
  ///
  /// The name of a region is the name of its query parameter. Regions that
  /// are active at the same time and the parameters of their staged nodes
  /// need different names. When a name is used twice, the error `GRC008512`
  /// is reported and only the first one is part of the URI.
  final String Function(Tree<Json> node) segmentOf;

  /// Does the node have a page of its own?
  final bool Function(Tree<Json> node) isPage;

  /// Does the node lie over the page it was opened from?
  final bool Function(Tree<Json> node) isLayer;

  /// The child to be opened with a node that has no page
  final Tree<Json>? Function(Tree<Json> node) defaultChildOf;

  /// Does moving within the region add an entry to the browser's history?
  final bool Function(Tree<Json> region) addsHistoryEntry;

  // ...........................................................................
  /// Converts a key in camel case into a URI segment in kebab case.
  ///
  /// `userSettings` becomes `user-settings`.
  static String kebabCase(String key) => key.replaceAllMapped(
    _upperCaseLetter,
    (match) => '${match.start == 0 ? '' : '-'}${match.group(0)!.toLowerCase()}',
  );

  // ######################
  // Private
  // ######################

  static final RegExp _upperCaseLetter = RegExp('[A-Z]');

  static GgRouteRole _isRoute(Tree<Json> node) => GgRouteRole.route;
  static String _keyOf(Tree<Json> node) => node.key;
  static bool _always(Tree<Json> node) => true;
  static bool _never(Tree<Json> node) => false;
  static Tree<Json>? _noChild(Tree<Json> node) => null;

  static GgRouteRole _exampleRoleOf(Tree<Json> node) =>
      switch (node.data['role']) {
        'region' => GgRouteRole.region,
        'none' => GgRouteRole.none,
        _ => GgRouteRole.route,
      };

  static String _exampleSegmentOf(Tree<Json> node) => kebabCase(node.key);

  static bool _exampleIsPage(Tree<Json> node) => switch (node.data['isPage']) {
    final bool isPage => isPage,
    _ => _exampleRoleOf(node) == GgRouteRole.route,
  };

  static Tree<Json>? _exampleDefaultChildOf(Tree<Json> node) {
    final key = node.data['defaultChild'];
    return key is String ? node.childByKey(key) : null;
  }
}
