// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

part of 'gg_route_tree_node.dart';

// #############################################################################
/// What all nodes of one route tree share: the way the tree is read and the
/// one [GgRouteTreeNode] there is for each node of the tree.
class _RouteTree {
  /// Constructor
  /// - [scheme] Tells how to read a given tree. Null when the tree grows with
  ///   the routes that are used.
  _RouteTree([this.scheme]);

  // ...........................................................................
  /// Tells how to read a given tree
  final GgRouteScheme? scheme;

  // ...........................................................................
  /// What is [node] for the router?
  GgRouteRole roleOf(Tree<Json> node) =>
      scheme?.roleOf(node) ?? GgRouteRole.route;

  // ...........................................................................
  /// The name of a route or region
  String nameOf(Tree<Json> node) => scheme?.segmentOf(node) ?? node.key;

  // ...........................................................................
  /// Adds a node just created. The first one is the root.
  void add(GgRouteTreeNode node) {
    final isRoot = _nodes.isEmpty;
    if (isRoot) {
      _root = node;
      node.tree.visit(_follow);
    }
    _nodes[node.tree] = node;

    // A growing tree is listened to again when its root is used after it was
    // disposed. A node created with the name of the staged one takes its
    // place.
    final isGrowing = scheme == null;
    if (isRoot || (isGrowing && !_isListening)) {
      _root.tree.addListener(_onTreeChange);
      _isListening = true;
    }
    if (isGrowing && !isRoot) {
      _resolve(node.tree.parent!);
    }
  }

  // ...........................................................................
  /// Removes a disposed node. The root stays known, so that it still can be
  /// used.
  void remove(GgRouteTreeNode node) {
    if (identical(node, _root)) {
      node.tree.removeListener(_onTreeChange);
      _isListening = false;
      return;
    }

    _nodes.remove(node.tree);
    if (scheme == null) {
      _staged.remove(node.tree);
    }
  }

  // ...........................................................................
  /// Returns the route node for a node of the tree
  GgRouteTreeNode nodeOf(Tree<Json> tree) {
    final existing = _nodes[tree];
    if (existing != null) {
      return existing;
    }

    final above = nodeOf(routeAbove(tree.parent!));
    final isRegion = roleOf(tree) == GgRouteRole.region;

    return GgRouteTreeNode._(
      tree: tree,
      shared: this,
      parent: isRegion ? null : above,
      owner: isRegion ? above : null,
    );
  }

  // ...........................................................................
  /// Returns [tree] or the next node above that is a route or region of its
  /// own. What lies below a node that means nothing to the router is none.
  Tree<Json> routeAbove(Tree<Json> tree) {
    var result = tree;
    for (var node = tree; !identical(node, _root.tree); node = node.parent!) {
      if (roleOf(node) == GgRouteRole.none) {
        result = node.parent!;
      }
    }
    return result;
  }

  // ...........................................................................
  /// Returns true if [tree] is a route or region of its own with [role]
  bool isOwn(Tree<Json> tree, GgRouteRole role) =>
      roleOf(tree) == role && identical(routeAbove(tree), tree);

  // ...........................................................................
  /// Returns the child of [tree] with a given name and role
  Tree<Json>? childByName(Tree<Json> tree, String name, GgRouteRole role) {
    if (scheme == null) {
      return role == GgRouteRole.route ? tree.childByKey(name) : null;
    }

    for (final child in tree.children) {
      if (roleOf(child) == role && nameOf(child) == name) {
        return child;
      }
    }
    return null;
  }

  // ...........................................................................
  /// Returns the nodes that exist for the children of [node]
  List<GgRouteTreeNode> knownNodesBelow(GgRouteTreeNode node) => [
    for (final child in node.tree.children) ?_nodes[child],
  ];

  // ...........................................................................
  /// Returns the route data of a node. Something else stored in their place
  /// counts as absent.
  static Json? dataOf(Tree<Json> tree) {
    final data = tree.data[GgRouteTreeNode.dataKey];
    return data is Json ? data : null;
  }

  // ...........................................................................
  /// Returns a value of the route data of a node. A value of another type
  /// than [T] counts as absent.
  static T? read<T extends Object>(Tree<Json> tree, String key) {
    final value = dataOf(tree)?[key];
    return value is T ? value : null;
  }

  // ...........................................................................
  /// Writes a value into the route data of a node. Null removes it.
  static void write(Tree<Json> tree, String key, Object? value) {
    const dataKey = GgRouteTreeNode.dataKey;
    final data = dataOf(tree);
    final current = data?[key];
    if (current == value) {
      return;
    }

    // Something that is no route data is in the way
    if (data == null && tree.data.containsKey(dataKey)) {
      tree.remove('./#$dataKey');
    }

    // Values must not be replaced by values of another type
    final isOtherType =
        current != null && current.runtimeType != value.runtimeType;
    if (value == null || isOtherType) {
      tree.remove('./#$dataKey/$key');
    }
    if (value != null) {
      tree.set<Object>('./#$dataKey/$key', value, extend: true);
    }
  }

  // ...........................................................................
  /// Returns the child of [parent] that is staged.
  ///
  /// The tree names it by its key. The node itself is remembered, because
  /// its key changes when a sibling with the same key is put before it.
  Tree<Json>? stagedChildOf(Tree<Json> parent) {
    final child = _staged[parent];
    return child != null && identical(child.parent, parent) ? child : null;
  }

  // ...........................................................................
  /// Stages a [child] of [parent]. Null unstages the one that is staged.
  void stage(Tree<Json> parent, Tree<Json>? child) {
    write(parent, 'active', child?.key);
    _staged[parent] = child;
  }

  // ...........................................................................
  /// Returns the nodes that carry route data together with all nodes above
  /// them. Nothing is stored about the routes of any other node.
  Set<Tree<Json>> get nodesWithState {
    final result = Set<Tree<Json>>.identity();
    for (final tree in _staged.keys) {
      Tree<Json>? node = tree;
      while (node != null && result.add(node)) {
        node = node.parent;
      }
    }
    return result;
  }

  // ...........................................................................
  /// Completes the position of a given tree: every active path ends at a
  /// page, and every visible region that must not be empty shows a route.
  void completePosition() {
    if (scheme != null) {
      _complete(_root);
      reportNameClashes();
    }
  }

  // ...........................................................................
  /// Marks the roots as staged that a restored position names only by their
  /// staged children, and completes the position.
  void completeRestoredPosition() {
    if (scheme == null) {
      return;
    }

    for (final node in _nodes.values.toList()) {
      final isShown = identical(node, _root) || node.stagedChild != null;
      if (node.isRoot && isShown && !node.isStaged) {
        node._setIsStaged(true);
      }
    }
    completePosition();
  }

  // ...........................................................................
  /// Brings the route nodes and the position in line with a given tree whose
  /// scheme answers differently than before.
  void refresh() {
    if (scheme == null) {
      return;
    }

    for (final node in _nodes.values.toList()) {
      if (!node.isDisposed && !_isUpToDate(node)) {
        final above = node._above;
        node.dispose();
        above?._reportChange();
      }
    }

    completePosition();

    for (final node in _nodes.values.toList()) {
      node._followScheme();
    }
  }

  // ...........................................................................
  /// Reports the names that have come to be used twice in the URI.
  ///
  /// The names of the active regions come first, the parameters of their
  /// staged nodes follow. Who comes first keeps the name.
  void reportNameClashes() {
    if (scheme == null) {
      return;
    }

    final regions = _root.activeRegions;
    final names = <String>{};
    final clashes = <String, GgRouteTreeNode>{};
    void take(String name, GgRouteTreeNode region) {
      if (!names.add(name)) {
        clashes.putIfAbsent(name, () => region);
      }
    }

    for (final region in regions.skip(1)) {
      take(region.regionName, region);
    }
    for (final region in regions) {
      for (final name in region.stagedParams.keys) {
        take(name, region);
      }
    }

    // A clash is reported once, when it comes up
    final known = _clashes;
    _clashes = clashes.keys.toSet();
    for (final MapEntry(key: name, value: region) in clashes.entries) {
      if (!known.contains(name)) {
        region.setError(
          GgRouteTreeNodeError(
            id: 'GRC008512',
            message:
                'The name "$name" is used more than once by the active '
                'regions and parameters. Only the first one is part of the '
                'URI.',
          ),
        );
      }
    }
  }

  // ######################
  // Private
  // ######################

  late final GgRouteTreeNode _root;

  final Map<Tree<Json>, GgRouteTreeNode> _nodes = {};

  bool _isListening = false;

  /// The nodes that carry route data, each with its staged child
  final Map<Tree<Json>, Tree<Json>?> _staged = {};

  /// The names used twice in the URI that have been reported
  Set<String> _clashes = const {};

  // ...........................................................................
  void _complete(GgRouteTreeNode root) {
    final path = root.stagedDescendants;
    final isClosed = path.isEmpty && root.isRegion;
    if (isClosed) {
      if (!root.isLayer) {
        root._stage();
      }
    } else {
      final end = path.lastOrNull ?? root;
      if (!end.isPage) {
        end._stage();
      }
    }

    for (final node in [root, ...root.stagedDescendants]) {
      node.regions.forEach(_complete);
    }
  }

  // ...........................................................................
  /// Returns false if the node is no longer what its route node stands for
  bool _isUpToDate(GgRouteTreeNode node) {
    final role = node.isRegion ? GgRouteRole.region : GgRouteRole.route;
    return identical(node, _root) || isOwn(node.tree, role);
  }

  // ...........................................................................
  /// Keeps the route nodes and the position in line with the tree
  void _onTreeChange(TreeChange<Json> change) {
    // The structure of a growing tree is changed by its route nodes only.
    // They report that themselves. What happens to the root node is not a
    // matter of the routes.
    final isStructureOfInterest =
        scheme != null && !identical(change.node, _root.tree);

    switch (change) {
      case TreeDataChange(:final node):
        if (change.touches(GgRouteTreeNode.dataKey)) {
          _onRouteDataChange(node);
        }
      case _ when !isStructureOfInterest:
        break;
      case TreeAddChange(:final node, :final parent):
        node.visit(_follow);
        _resolve(parent);
        _report(parent);
      case TreeMoveChange(:final parent):
        _report(parent);
      case TreeRemoveChange(:final node, :final parent):
        _onRemoved(node, parent);
      case TreeKeyChange(:final node, :final oldKey):
        _onKeyChange(node, oldKey);
    }
  }

  // ...........................................................................
  void _onRouteDataChange(Tree<Json> tree) {
    _follow(tree);
    final node = _nodes[tree];
    node == null ? _report(tree) : node._onRouteDataChange();
  }

  // ...........................................................................
  /// Follows a node that was taken out of [parent]
  void _onRemoved(Tree<Json> node, Tree<Json> parent) {
    // A node that was put to another place of the tree keeps its position.
    // Only its route nodes are created anew.
    final isGone = !_contains(node);
    node.visit((e) {
      _nodes[e]?.dispose();
      if (isGone) {
        _staged.remove(e);
      }
    });

    if (identical(_staged[parent], node)) {
      stage(parent, null);
    }
    _report(parent);
    completePosition();
  }

  // ...........................................................................
  /// Follows a node that has got another key
  void _onKeyChange(Tree<Json> node, String oldKey) {
    final parent = node.parent;
    if (parent == null) {
      return;
    }

    if (identical(_staged[parent], node)) {
      stage(parent, node);
    } else {
      _resolve(parent);
    }

    const lastKey = GgRouteTreeNode._lastKey;
    if (read<String>(parent, lastKey) == oldKey) {
      write(parent, lastKey, node.key);
    }
    _report(parent);
  }

  // ...........................................................................
  /// Returns true if [node] is a part of the tree
  bool _contains(Tree<Json> node) {
    Tree<Json>? above = node;
    while (above != null && !identical(above, _root.tree)) {
      above = above.parent;
    }
    return above != null;
  }

  // ...........................................................................
  /// Remembers the staged child the route data of [tree] name
  void _follow(Tree<Json> tree) {
    final data = dataOf(tree);
    if (data == null) {
      _staged.remove(tree);
      return;
    }

    // The child remembered is kept as long as the tree names its key
    final key = data['active'];
    final staged = stagedChildOf(tree);
    final isUpToDate = staged != null && staged.key == key;
    if (!isUpToDate) {
      _staged[tree] = key is String ? tree.childByKey(key) : null;
    }
  }

  // ...........................................................................
  /// Looks for the staged child by its key when the one remembered is gone
  void _resolve(Tree<Json> parent) {
    final isGone = _staged.containsKey(parent) && stagedChildOf(parent) == null;
    if (isGone) {
      _follow(parent);
    }
  }

  // ...........................................................................
  /// Reports a change to the next node there is towards the root
  void _report(Tree<Json> tree) {
    Tree<Json>? node = tree;
    while (node != null && _nodes[node] == null) {
      node = node.parent;
    }
    _nodes[node]?._reportChange();
  }
}
