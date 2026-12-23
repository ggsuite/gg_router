// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'gg_route_tree_node.dart';

// #############################################################################
/// A page together with the layer it is shown on.
///
/// The staged path of a region is cut into layers: a node that lies over the
/// page it was opened from starts a new one, see [GgRouteTreeNode.isLayer].
/// Each layer shows the deepest page there is in its part of the path.
class GgRouteLayer {
  /// Constructor
  /// - [start] The node the layer starts with
  /// - [page] The node whose page is shown on the layer
  const GgRouteLayer({required this.start, required this.page});

  /// Creates an example layer for tests and docs: the lowest layer of a
  /// tree, showing the page of the root.
  factory GgRouteLayer.example({
    GgRouteTreeNode? start,
    GgRouteTreeNode? page,
  }) {
    final first = start ?? GgRouteTreeNode.newRoot();
    return GgRouteLayer(start: first, page: page ?? first);
  }

  /// The node the layer starts with
  final GgRouteTreeNode start;

  /// The node whose page is shown on the layer
  final GgRouteTreeNode page;

  @override
  String toString() => '${start.path} -> ${page.path}';
}

// #############################################################################
/// Reads layers and directions from the position in a route tree
extension GgRouteLayers on GgRouteTreeNode {
  // ...........................................................................
  /// The layers of the region this root node belongs to, the lowest first.
  /// It is empty when the region is closed.
  List<GgRouteLayer> get layers {
    final isClosed = isLayer && (isRegion ? !isOpen : stagedChild == null);
    if (isClosed) {
      return const [];
    }

    final result = <GgRouteLayer>[];
    GgRouteTreeNode start = this;
    GgRouteTreeNode? page;

    for (final node in [this, ...stagedDescendants]) {
      final startsLayer = node.isLayer && !identical(node, this);
      if (startsLayer) {
        result.addAll([
          if (page != null) GgRouteLayer(start: start, page: page),
        ]);
        start = node;
        page = null;
      }
      page = node.isPage ? node : page;
    }

    return [
      ...result,
      if (page != null) GgRouteLayer(start: start, page: page),
    ];
  }

  // ...........................................................................
  /// The position of the node within the region: the index of each node of
  /// its path among the siblings.
  List<int> get orderInRegion => parent == null
      ? const []
      : [
          ...parent!.orderInRegion,
          parent!.tree.children.toList().indexOf(tree),
        ];

  // ...........................................................................
  /// Returns true if going from [other] to this node is going forward: to a
  /// later sibling or deeper into the tree.
  bool isAfter(GgRouteTreeNode other) {
    final own = orderInRegion;
    final others = other.orderInRegion;

    for (var i = 0; i < own.length && i < others.length; i++) {
      if (own[i] != others[i]) {
        return own[i] > others[i];
      }
    }
    return own.length > others.length;
  }
}
