// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:async';
import 'dart:convert';

import 'package:gg_json/gg_json.dart';
import 'package:gg_once_per_cycle/gg_once_per_cycle.dart';
import 'package:gg_tree/gg_tree.dart';
import 'package:gg_value/gg_value.dart';

import 'gg_route_scheme.dart';

part 'gg_route_params_store.dart';
part 'gg_route_tree.dart';

// #############################################################################
/// An error that is reported when a URI cannot be assigned to a route path
class GgRouteTreeNodeError extends Error {
  // ...........................................................................
  GgRouteTreeNodeError({required this.id, required this.message, this.node});

  // ...........................................................................
  final String message;
  final String id;
  final GgRouteTreeNode? node;

  // ...........................................................................
  GgRouteTreeNodeError withNode(GgRouteTreeNode node) {
    return GgRouteTreeNodeError(id: id, message: message, node: node);
  }

  // ...........................................................................
  @override
  String toString() => 'Error $id: $message';
}

// #############################################################################
/// GgRouteTreeNode represents a node in a route tree.
///
/// It is a view on a node of a [Tree]. The structure of the routes and the
/// position of the user are data of that tree: every node keeps its staged
/// child, its parameters and its semantic label under the key [dataKey].
/// Outside the tree remain things that are no data: streams, error handlers,
/// and marks that only live while a transition runs.
class GgRouteTreeNode {
  // ########################
  // Constructor & Destructor
  // ########################

  /// The node's constructor. Adds a node to a tree growing with its routes.
  GgRouteTreeNode({required String name, GgRouteTreeNode? parent})
    : this._(
        tree: _createTree(name, parent),
        shared: parent?._shared ?? _RouteTree(),
        parent: parent,
      );

  /// Create a root node
  factory GgRouteTreeNode.newRoot() => GgRouteTreeNode(name: rootName);

  // ...........................................................................
  /// Create the root node for a given tree.
  ///
  /// All routes are known from the beginning: a path that is not part of the
  /// tree is an error, no node is ever created.
  ///
  /// The tree may change while it is navigated on. A node that is removed
  /// loses its route nodes, and the position is led back to a page. A node
  /// that is removed and added again at another place keeps its data, but
  /// gets new route nodes: the ones handed out before are disposed.
  ///
  /// Only changes of the route data are noticed, see [dataKey]. Call
  /// [refresh] when other data the [scheme] reads have changed.
  /// - [tree] The tree to navigate on. The position is written into it.
  /// - [scheme] Tells which nodes are routes and regions.
  factory GgRouteTreeNode.fromTree(
    Tree<Json> tree, {
    GgRouteScheme scheme = const GgRouteScheme(),
  }) => GgRouteTreeNode._(tree: tree, shared: _RouteTree(scheme));

  // ...........................................................................
  GgRouteTreeNode._({
    required this.tree,
    required this._shared,
    this.parent,
    this.owner,
  }) {
    _shared.add(this);
    _initOnChange();
    _initParams();
    _initStreams();
    _initOwnOrChildParamChange();
    _schemeAnswers = _askScheme();
  }

  // ...........................................................................
  /// The name of every root node
  static const rootName = '_ROOT_';

  /// The key the router keeps its data under within the data of a tree node.
  /// Nobody else must write it.
  static const dataKey = 'route';

  // ...........................................................................
  /// Call this function when the node is about to be disposed.
  ///
  /// The nodes of a given tree remain as they are, together with the position.
  void dispose() {
    if (_isDisposed) {
      return;
    }

    for (final node in _shared.knownNodesBelow(this)) {
      node.dispose();
    }

    _isDisposed = true;

    if (!hasGivenTree) {
      _setIsStaged(false);
      tree.parent = null;
    }

    _shared.remove(this);

    for (var d in _dispose.reversed) {
      d();
    }
    _dispose.clear();
  }

  // ...........................................................................
  /// Returns true, once dispose was called
  bool get isDisposed => _isDisposed;

  // ...........................................................................
  /// A string representation of the node outputting the path of the node.
  @override
  String toString() {
    return path;
  }

  // ############################
  // Name & Parent & Index & Root
  // ############################

  // ...........................................................................
  /// The node of the tree this node is a view on
  final Tree<Json> tree;

  // ...........................................................................
  /// Returns true if the routes come from a given tree, see
  /// [GgRouteTreeNode.fromTree]. Otherwise the tree grows with the routes.
  bool get hasGivenTree => _shared.scheme != null;

  // ...........................................................................
  /// The name of the node. The name will appear as path segment in the URI.
  String get name => isRoot ? rootName : _shared.nameOf(tree);

  /// ..........................................................................
  /// Returns true if name only contains letters, numbers, minus and underscore
  static bool isValidName(String name) {
    return name == '*' || _nameRegEx.allMatches(name).isNotEmpty;
  }

  // ...........................................................................
  /// The parent node.
  final GgRouteTreeNode? parent;

  // ...........................................................................
  ///  The root parent of this node or the node itself, when it is a node.
  GgRouteTreeNode get root {
    var result = this;
    while (result.parent != null) {
      result = result.parent!;
    }

    return result;
  }

  // ...........................................................................
  /// Returns true, if this node is root.
  bool get isRoot => parent == null;

  // ...........................................................................
  /// Returns the index in the parent's children array.
  int? widgetIndex;

  // ############################
  // Regions, pages and layers
  // ############################

  // ...........................................................................
  /// The node a region hangs on. Null for all other nodes.
  ///
  /// The root node of a region has no [parent], because its routes have a
  /// path of their own.
  final GgRouteTreeNode? owner;

  // ...........................................................................
  /// Returns true if this is the root node of a region
  bool get isRegion => owner != null;

  // ...........................................................................
  /// The name of the region, i.e. of its query parameter in the URI.
  ///
  /// The regions that are active at the same time and the parameters of
  /// their staged nodes need different names. When a name is used twice, the
  /// error `GRC008512` is reported and only the first one is part of the
  /// URI: regions come before parameters, outer ones before inner ones.
  String get regionName => isRegion ? _shared.nameOf(tree) : rootName;

  // ...........................................................................
  /// The root nodes of the regions hanging on this node
  Iterable<GgRouteTreeNode> get regions => [
    for (final child in tree.children)
      if (_shared.roleOf(child) == GgRouteRole.region) _shared.nodeOf(child),
  ];

  // ...........................................................................
  /// This root node and the root nodes of all regions that are open and hang
  /// on a staged node, from the outside to the inside. See [isOpen].
  List<GgRouteTreeNode> get activeRegions => [
    this,
    for (final node in [this, ...stagedDescendants])
      for (final region in node.regions)
        if (region.isOpen) ...region.activeRegions,
  ];

  // ...........................................................................
  /// Returns true if the node has a page of its own
  bool get isPage => _shared.scheme?.isPage(tree) ?? true;

  // ...........................................................................
  /// Returns true if the node lies over the page it was opened from
  bool get isLayer => _shared.scheme?.isLayer(tree) ?? false;

  // ...........................................................................
  /// Returns true if moving within the region of this node adds an entry to
  /// the history of the browser
  bool get addsHistoryEntry =>
      _shared.scheme?.addsHistoryEntry(root.tree) ?? true;

  // ...........................................................................
  /// Returns true if this root node shows something.
  ///
  /// A region is open while one of its routes is staged. A region that is a
  /// layer and has a page of its own is also open at that page: when it is
  /// staged itself and none of its routes is.
  bool get isOpen =>
      !isRegion || stagedChild != null || (isLayer && isPage && isStaged);

  // ...........................................................................
  /// Closes a region: neither the region nor one of its routes is staged
  /// anymore.
  ///
  /// The region remembers where it was closed. Navigate to `_LAST_` to open
  /// it there again.
  void close() {
    // A region that is closed already keeps what it remembers
    if (isRegion && isOpen) {
      _writeRouteData(_lastKey, stagedChild?.tree.key ?? _ownPage);
    }
    stagedChild?.needsFade = true;
    stagedChild?._setIsStaged(false);
    _setIsStaged(false);
  }

  // ############################
  // onChange
  // ############################

  /// Informs about any changes of the node itself as well as its children.
  Stream<void> get onChange => _onChange.stream;

  // ######################
  // isStaged
  // ######################

  // ...........................................................................
  /// Returns true if this node is staged.
  bool get isStaged => parent == null
      ? _RouteTree.read<bool>(tree, 'staged') == true
      : identical(_shared.stagedChildOf(parent!.tree), tree);

  /// ...........................................................................
  /// Sets back staging for the node and it's children
  void resetStaging({bool recursive = false}) {
    _setIsStaged(false);
    if (recursive) {
      for (var child in children) {
        child.resetStaging(recursive: recursive);
      }
    }
  }

  // ######################
  // Children
  // ######################

  // ...........................................................................
  /// Returns the node's children.
  Iterable<GgRouteTreeNode> get children => [
    for (final child in tree.children)
      if (_shared.roleOf(child) == GgRouteRole.route) _shared.nodeOf(child),
  ];

  // ...........................................................................
  /// Returns a child node with [name]. If none exists, one is created.
  ///
  /// In a given tree nothing is created. There, a [GgRouteTreeNodeError] is
  /// thrown when the child does not exist.
  GgRouteTreeNode findOrCreateChild(String name) {
    if (isIndexChild) {
      throw ArgumentError(
        'The route "$path" is an index routes and must not have children.',
      );
    }

    var child = this.child(name);
    if (child == null) {
      child = GgRouteTreeNode(name: name, parent: this);
      _reportChange();
    }
    return child;
  }

  // ...........................................................................
  /// Returns a child node with [name]. If none exists, null is returned
  GgRouteTreeNode? child(String name) {
    final child = _shared.childByName(tree, name, GgRouteRole.route);
    return child == null ? null : _shared.nodeOf(child);
  }

  // ...........................................................................
  /// The default child is chosen, when you want to navigate to _LAST_ and
  /// no child is already staged.
  String? defaultChildName;

  // ...........................................................................
  /// Returns the default child if some exists
  GgRouteTreeNode? get defaultChild {
    if (defaultChildName != null) {
      return child(defaultChildName!);
    }

    final defaultChild = _shared.scheme?.defaultChildOf(tree);
    final isRoute =
        defaultChild != null && _shared.isOwn(defaultChild, GgRouteRole.route);
    return isRoute ? _shared.nodeOf(defaultChild) : null;
  }

  // ...........................................................................
  /// Returns true if the node has a child with [name].
  bool hasChild({required String name}) => child(name) != null;

  // ...........................................................................
  /// Removes the [child]. The nodes of a given tree are not removed. There,
  /// the child is unstaged only.
  void removeChild(GgRouteTreeNode child) {
    final isChild =
        identical(child.parent, this) &&
        identical(child.tree.parent, tree) &&
        !child.isDisposed;
    if (!isChild) {
      throw ArgumentError(
        'The child to be remove is not a child of this node.',
      );
    }

    if (hasGivenTree) {
      child._setIsStaged(false);
    } else {
      child.dispose();
      _reportChange();
    }
  }

  // ...........................................................................
  bool get isIndexChild => name == '_INDEX_';

  // ...........................................................................
  /// Returns descendant that matches the path. Creates the node when needed.
  /// - `.` addresses node itself
  /// - `..` addresses parent node
  /// - '_LAST_' - addresses child that was last staged or the defaultChild.
  ///   For a closed region it is the page the region was closed at.
  GgRouteTreeNode descendants({required List<String> path}) {
    var result = (isIndexChild ? parent : this)!;

    for (var element in path) {
      if (element == '.' || element == '') {
        result = result;
      } else if (element == '..') {
        if (result.parent == null) {
          throw ArgumentError('Invalid path "${path.join('/')}"');
        }
        result = result.parent!;
      } else if (element == '_LAST_') {
        GgRouteTreeNode? stagedChild = result._lastChild;

        while (stagedChild != null) {
          result = stagedChild;
          stagedChild = stagedChild.stagedChild ?? result.defaultChild;
        }
      } else {
        result = result.findOrCreateChild(element);
      }
    }

    return result;
  }

  // ...........................................................................
  List<GgRouteTreeNode> get ancestors {
    List<GgRouteTreeNode> result = [];
    GgRouteTreeNode? node = this;
    while (node != null) {
      result.add(node);
      node = node.parent;
    }
    return result;
  }

  // ...........................................................................
  GgRouteTreeNode nodeForPath(String path) {
    return _startElement(path).descendants(path: path.split('/'));
  }

  // ######################
  // Staged child
  // ######################

  // ...........................................................................
  /// Returns the staged child or null if no child is staged.
  GgRouteTreeNode? get stagedChild {
    final child = _shared.stagedChildOf(tree);
    return child == null || _shared.roleOf(child) != GgRouteRole.route
        ? null
        : _shared.nodeOf(child);
  }

  // ...........................................................................
  /// Informs if the staged child did change.
  Stream<GgRouteTreeNode?> get stagedChildDidChange => _stagedChild.stream;

  // ######################
  // Visible Route
  // ######################

  // ...........................................................................
  /// Returns a list containing all staged descendants.
  List<GgRouteTreeNode> get stagedDescendants {
    GgRouteTreeNode? stagedChild = this.stagedChild;

    final List<GgRouteTreeNode> result = [];
    while (stagedChild != null) {
      result.add(stagedChild);
      stagedChild = stagedChild.stagedChild;
    }

    return result;
  }

  // ...........................................................................
  /// Returns a list containing all staged descendants inkl. the node itself.
  List<GgRouteTreeNode> get stagedDescendantsInklSelf {
    final result = <GgRouteTreeNode>[];
    GgRouteTreeNode? node = this;
    while (node != null) {
      if (node.isStaged) {
        result.add(node);
        node = node.stagedChild;
      } else {
        break;
      }
    }

    return result;
  }

  // ######################
  // Fade in and out
  // ######################

  // ...........................................................................
  /// Returns true if this node needs to be faded in when staged
  /// or faded out when not staged. The value is reset by GgRouterWidget
  /// after the node has been faded in or out.
  bool needsFade = false;

  // ...........................................................................
  /// Returns the child that needs to be faded in
  GgRouteTreeNode? get childToBeFadedIn {
    GgRouteTreeNode? result;
    for (var child in children) {
      if (child.needsFade && child.isStaged) {
        result = child;
      }
    }

    return result;
  }

  // ...........................................................................
  /// Returns the child that needs to be faded out
  GgRouteTreeNode? get childToBeFadedOut {
    GgRouteTreeNode? result;
    for (var child in children) {
      if (child.needsFade && !child.isStaged) {
        result = child;
      }
    }

    return result;
  }

  // ...........................................................................
  /// Returns a stream informing when isStaged changes.
  Stream<bool> get onIsStaged => _isStaged.stream;

  // ######################
  // Params
  // ######################

  // ...........................................................................
  /// Finds or route param with [name].
  /// If no param exists, one is created and initialized with [seed].
  ///
  /// In a given tree the name must not be used by an active region or by a
  /// parameter of another active region, see [regionName].
  /// - [stringify] is used to convert the value of the parameter to string.
  /// - [parse] is used parse a string into the value
  GgValue<T> findOrCreateParam<T>({
    required String name,
    required T seed,
    T Function(String)? parse,
    String Function(T)? stringify,
  }) {
    final es = uriParamForName(name);

    final isRegionName =
        _shared.childByName(tree, name, GgRouteRole.region) != null;
    if (isRegionName || hasChild(name: name)) {
      throw GgRouteTreeNodeError(
        id: 'GRC008478',
        message:
            'Error: Cannot create param with name "$name". '
            'There is already a child node with the same name.',
      );
    }

    if (es != null) {
      _removeUriParamForParam(name);
    }

    final isNew = !hasParam(name);
    var result = _params.findOrCreateParam<T>(
      seed: seed,
      uriParam: es,
      name: name,
      parse: parse,
      stringify: stringify,
    );

    if (isNew) {
      _shared.reportNameClashes();
    }

    return result;
  }

  // ...........................................................................
  /// Returns the parameter with [name] or null if no parameter with name exists.
  GgValue<T>? param<T>(String name) => _params.param(name);

  // ...........................................................................
  /// Returns the param from this node or its parents.
  GgValue<T>? ownOrParentParam<T>(String name) {
    GgValue<T>? result;
    GgRouteTreeNode? node = this;
    while (node != null && result == null) {
      result = node.param<T>(name);
      node = node.parent;
    }

    return result;
  }

  // ...........................................................................
  /// Returns all parameters of the staged path.
  Map<String, GgValue> get stagedParams {
    Map<String, GgValue> result = {};
    GgRouteTreeNode? node = this;
    while (node != null) {
      result.addAll(node._params.values);
      node = node.stagedChild;
    }

    return result;
  }

  // ...........................................................................
  /// Returns true if param with [name] exists, otherwise false is returned.
  bool hasParam(String name) => _params.hasParam(name);

  // ...........................................................................
  /// A stream that informs when the node's parameters change.
  Stream<void> get onOwnParamChange => _params.onChange;

  // ...........................................................................
  /// A stream that informs when the node's own or its child parameters change.
  Stream<void> get onOwnOrChildParamChange => _ownOrChildParamChange.stream;

  // ######################
  // Path
  // ######################

  // ...........................................................................
  /// Returns the path of this node as a list of segments.
  List<String> get pathSegments =>
      parent == null ? [] : [...parent!.pathSegments, name];

  // ...........................................................................
  /// Returns the path of this node as a string.
  String get path => '/${pathSegments.join('/')}';

  // ...........................................................................
  /// Returns the hash of the own path.
  int get pathHashCode => path.hashCode;

  // ######################
  // Navigation
  // ######################

  // ...........................................................................
  /// Returns the path of staged children as a list of path segments.
  List<String> get stagedChildPathSegments =>
      stagedDescendants.map((e) => e.name).toList();

  // ...........................................................................
  /// Creates and activates children according to the segments in [path]
  /// - `..` addresses parent node
  /// - `.` addresses node itself
  set stagedChildPathSegments(List<String> path) {
    final GgRouteTreeNode node;
    try {
      node = descendants(path: path);
    } on GgRouteTreeNodeError catch (error) {
      // A growing tree throws, as it always did
      if (!hasGivenTree) {
        rethrow;
      }
      setError(error);
      return;
    }

    node._stage();
    _shared.completePosition();
  }

  // ...........................................................................
  String get stagedChildPath {
    final result = stagedChildPathSegments;
    if (result.isNotEmpty && result.last == '_INDEX_') {
      result.remove('_INDEX_');
    }

    return result.join('/');
  }

  // ...........................................................................
  /// Activates the path in the node hierarchy.
  /// - [path] can be absolute, e.g. `/a/b/c`
  /// - [path] can be relative, e.g. `b/c` or `./b/c`
  /// - [path] can address parent element, e.g. `../`
  /// - [path] can address root, e.g. `/`
  void navigateTo(String path) => _navigateTo(path);

  // ...........................................................................
  /// Navigates to the route of any node of the tree.
  ///
  /// All regions the node lies in are moved, the others remain where they
  /// are. For a node that is no route the next route above is taken. That
  /// also holds for everything below such a node.
  void navigateToTree(Tree<Json> target) {
    _shared.nodeOf(_shared.routeAbove(target))._show();
    _shared.completePosition();
  }

  // ...........................................................................
  /// Brings the routes in line with a given tree after data the
  /// [GgRouteScheme] reads have changed.
  ///
  /// The router notices changes of its own data only, see [dataKey]. Call
  /// this method when you have changed what the scheme answers from, e.g.
  /// the role or the name of a node. Then
  ///
  /// - nodes that are no route or region anymore lose their route node,
  /// - every active path is led back to a page,
  /// - [onChange] and the other streams fire where something has changed.
  ///
  /// It does nothing in a tree that grows with its routes.
  void refresh() => _shared.refresh();

  // ######################
  // Uri parameters
  // ######################

  /// Use [uriParams] to apply parameters taken from a URI to the staged tree.
  /// These parameters are used to initialize node parameters.
  Map<String, dynamic> uriParams = {};

  // ...........................................................................
  /// Returns the URI parameter for a given parameter [name].
  /// Returns null, if no URI parameter exists for that name.
  dynamic uriParamForName(String name) {
    GgRouteTreeNode? node = this;
    dynamic seed;
    while (node != null && seed == null) {
      seed = node.uriParams[name];
      node = node._above;
    }

    return seed;
  }

  // ######################
  // Error Handling
  // ######################

  // ...........................................................................
  /// Handle error or propagate it up the tree.
  void setError(GgRouteTreeNodeError error) {
    final err = error.node == null ? error.withNode(this) : error;
    _errorHandler?.call(err);
    if (_errorHandler == null) {
      if (_above != null) {
        _above?.setError(err);
      } else {
        throw Exception(
          '$err \n'
          'Please set an error handler using "node.errorHandler = ...", to capture routing errors.',
        );
      }
    }
  }

  // ...........................................................................
  /// Set an [errorHandler] which informs about errors. E.g., if a URI cannot be
  /// applied to the node tree, this error handler will be called.
  /// You can set an error handler only one time.
  set errorHandler(void Function(GgRouteTreeNodeError)? errorHandler) {
    if (errorHandler != null && _errorHandler != null) {
      throw ArgumentError(
        'This node already has an error handler. Please remove previous error handler.',
      );
    }

    _errorHandler = errorHandler;
  }

  // ...........................................................................
  /// Returns the error handler.
  void Function(GgRouteTreeNodeError)? get errorHandler => _errorHandler;

  // ######################
  // JSON handling
  // ######################

  // ...........................................................................
  /// This key is used to store the staged child name to JSON
  static const stagedChildJsonKey = '__stagedChild';
  static const semanticLabelJsonKey = '__semanticLabel';

  /// This key marks a region that is open at its own page in JSON
  static const isOpenJsonKey = '__isOpen';

  /// This key is used to store where a region was closed to JSON
  static const lastChildJsonKey = '__lastChild';

  // ...........................................................................
  /// Reads the JSON string and creates routes and  parameters. Parameters that
  /// are not still existing in the route tree are safed in the right nodes for
  /// later use.
  set json(String json) {
    parseJson(json: json, parseAllParamsDirectly: false);
  }

  // ...........................................................................
  /// Reads the JSON string and creates routes and  parameters. Parameters that
  /// are not still existing in the route tree are safed in the right nodes for
  /// later use, but only if parseAllParamsDirectly is false.
  void parseJson({required String json, parseAllParamsDirectly = false}) {
    late Object object;
    try {
      object = jsonDecode(json);
    } catch (e) {
      throw GgRouteTreeNodeError(
        id: 'GRC008475',
        message: 'Error while decoding JSON: $e',
      );
    }

    try {
      _parseJson(object, parseAllParamsDirectly);
    } finally {
      _shared.completeRestoredPosition();
    }
  }

  // ...........................................................................
  /// Converts the route tree into a JSON string
  String get json {
    final json = _generateJson(hasGivenTree ? _shared.nodesWithState : null);
    return jsonEncode(json);
  }

  // ######################
  // Semantics
  // ######################

  // ...........................................................................
  /// Assigns a semantic label to the node
  set semanticLabel(String label) => _writeRouteData('label', label);

  // ...........................................................................
  /// Returns the semantic label of the node or the node when none has
  /// been set.
  String get semanticLabel {
    return _semanticLabel ?? (name == '_INDEX_' ? parent!.semanticLabel : name);
  }

  // ...........................................................................
  String semanticLabelForPath(String path) {
    final node = nodeForPath(path);
    return node.semanticLabel;
  }

  // ...........................................................................
  void setSemanticLabelForPath({required String path, required String label}) {
    final node = nodeForPath(path);
    node.semanticLabel = label;
  }

  // ######################
  // Private
  // ######################

  final List<Function()> _dispose = [];
  bool _isDisposed = false;

  /// What all nodes of the tree share
  final _RouteTree _shared;

  /// The next node towards the root of the whole tree
  GgRouteTreeNode? get _above => parent ?? owner;

  static final _nameRegEx = RegExp(
    r'^[\w\d_-]+$',
    caseSensitive: false,
    multiLine: false,
  );

  // ########
  // Create
  static Tree<Json> _createTree(String name, GgRouteTreeNode? parent) {
    _checkConsistency(name, parent);

    // A node created with the name of an existing one takes its place
    parent?.tree.childByKey(name)?.parent = null;

    return Tree<Json>(
      key: name,
      parent: parent?.tree,
      data: {},
      isValidJsonKey: isValidName,
    );
  }

  // ...........................................................................
  static void _checkConsistency(String name, GgRouteTreeNode? parent) {
    if (parent == null && name != rootName) {
      throw GgRouteTreeNodeError(
        id: 'GRC008501',
        message: 'Root nodes must have name "_ROOT_".',
      );
    }

    if (name == rootName && parent != null) {
      throw GgRouteTreeNodeError(
        id: 'GRC008503',
        message: 'Nodes with name "_ROOT_" are root nodes and must not have a parent.',
      );
    }

    if (!isValidName(name)) {
      throw GgRouteTreeNodeError(
        id: 'GRC008502',
        message:
            'The name "$name" is not a valid node name. Node names must only contain letters, numbers, underscore or minus.',
      );
    }

    if (parent?.hasGivenTree ?? false) {
      throw GgRouteTreeNodeError(
        id: 'GRC008510',
        message: 'Route "${parent!.path}" has no child named "$name".',
        node: parent,
      );
    }
  }

  // ############
  // Data in tree

  // ...........................................................................
  /// Writes a value into the route data of the tree. Null removes it.
  void _writeRouteData(String key, Object? value) =>
      _RouteTree.write(tree, key, value);

  // ...........................................................................
  /// Hands changes of the route data over to streams and parameters
  void _onRouteDataChange() {
    _updateStreams();
    _params.read();
  }

  // ...........................................................................
  /// Feeds the streams with what the tree says now
  void _updateStreams() {
    _stagedChild.value = stagedChild;
    for (final node in [this, ..._shared.knownNodesBelow(this)]) {
      node._isStaged.value = node.isStaged;
    }
  }

  // ...........................................................................
  /// What the scheme said about this node when it was asked the last time
  late (String, bool, bool) _schemeAnswers;

  (String, bool, bool) _askScheme() =>
      (isRegion ? regionName : name, isPage, isLayer);

  // ...........................................................................
  /// Tells the listeners when the scheme says something else than before
  void _followScheme() {
    final answers = _askScheme();
    if (answers != _schemeAnswers) {
      _schemeAnswers = answers;
      _reportChange();
    }
    _updateStreams();
  }

  // ########
  // params

  // ...........................................................................
  late final _Params _params;
  void _initParams() {
    _params = _Params(this);
    _dispose.add(_params.dispose);

    // Inform about parameter changes
    final s = _params.onChange.listen((event) {
      _reportChange();
    });
    _dispose.add(s.cancel);
  }

  // ...........................................................................
  final _ownOrChildParamChange = StreamController<void>.broadcast();
  late GgOncePerCycle _triggerOwnOrChildParamChange;

  void _initOwnOrChildParamChange() {
    _dispose.add(() => _ownOrChildParamChange.close());

    _triggerOwnOrChildParamChange = GgOncePerCycle(
      task: () {
        if (!_ownOrChildParamChange.isClosed &&
            _ownOrChildParamChange.hasListener) {
          _ownOrChildParamChange.add(null);
        }
      },
    );

    final s = onOwnParamChange.listen((_) => _reportParamChange());
    _dispose.add(s.cancel);
  }

  // ...........................................................................
  void _reportParamChange() {
    _triggerOwnOrChildParamChange.trigger();
    _above?._reportParamChange();
  }

  // # URI Params

  // ...........................................................................
  String? _removeUriParamForParam(String name) {
    // Early seed is only used the first time
    GgRouteTreeNode? node = this;
    String? seed;
    while (node != null && seed == null) {
      if (node.uriParams.containsKey(name)) {
        node.uriParams.remove(name);
      }
      seed = node.uriParams[name];
      node = node._above;
    }

    return seed;
  }

  // ########
  // onChange

  // ...........................................................................
  final _onChange = StreamController.broadcast();
  late GgOncePerCycle _onChangeTrigger;

  // ...........................................................................
  void _initOnChange() {
    _dispose.add(_onChange.close);
    _onChangeTrigger = GgOncePerCycle(
      task: () {
        if (_onChange.hasListener) {
          _onChange.add(null);
          _above?._reportChange();
        }
      },
    );
    _dispose.add(_onChangeTrigger.dispose);
  }

  // ...........................................................................
  void _reportChange() {
    _onChangeTrigger.trigger();
    _above?._reportChange();
  }

  // ########
  // Staging

  /// The key a closed region keeps the key of the child under that was open
  static const _lastKey = 'last';

  /// Stands for the page of the region itself where a child is named
  static const _ownPage = '.';

  // ...........................................................................
  /// The child `_LAST_` leads to. Null when it leads to the node itself.
  GgRouteTreeNode? get _lastChild {
    final last = isOpen ? null : _RouteTree.read<String>(tree, _lastKey);
    if (last == _ownPage) {
      return null;
    }

    final child = last == null ? null : tree.childByKey(last);
    final isRoute = child != null && _shared.isOwn(child, GgRouteRole.route);
    return isRoute ? _shared.nodeOf(child) : stagedChild ?? defaultChild;
  }

  // ...........................................................................
  /// Feeds the stream returned by [onIsStaged]
  late final GgValue<bool> _isStaged;

  /// Feeds the stream returned by [stagedChildDidChange]
  late final GgValue<GgRouteTreeNode?> _stagedChild;

  // ...........................................................................
  void _initStreams() {
    _isStaged = GgValue(seed: isStaged);
    _stagedChild = GgValue(seed: stagedChild);
    _dispose.add(_isStaged.dispose);
    _dispose.add(_stagedChild.dispose);

    final s = _stagedChild.stream.listen((_) => _reportChange());
    _dispose.add(s.cancel);
  }

  // ...........................................................................
  void _setIsStaged(bool b) {
    if (parent == null) {
      _writeRouteData('staged', b ? true : null);
      if (b) {
        _writeRouteData(_lastKey, null);
      }
    } else if (b) {
      _shared.stage(parent!.tree, tree);
    } else if (isStaged) {
      _shared.stage(parent!.tree, null);
    }

    _reportChange();
  }

  // ...........................................................................
  /// Stages this node together with all nodes above within its region
  void _stage() {
    final node = _nodeToShow;
    final newStagedNodes = node.ancestors.reversed.toList();
    final oldStagedNodes = root.stagedDescendantsInklSelf;

    // Find the first level the paths differ on
    var level = 0;
    while (level < newStagedNodes.length &&
        level < oldStagedNodes.length &&
        newStagedNodes[level] == oldStagedNodes[level]) {
      level++;
    }

    // Only the first staged or unstaged children in the tree are faded.
    final firstNew = newStagedNodes.elementAtOrNull(level);
    final firstOld = oldStagedNodes.elementAtOrNull(level);
    firstNew?.needsFade = true;
    firstOld?.needsFade = true;

    // All new nodes are staged
    for (final newStagedNode in newStagedNodes.skip(level)) {
      newStagedNode._setIsStaged(true);
    }

    // But only the first unstaged node is unstaged.
    // Thus staging the old node again will restore the children
    firstOld?._setIsStaged(false);

    // Reset staging for the node's children
    node.stagedChild?.resetStaging(recursive: false);
  }

  // ...........................................................................
  /// The node to be staged when somebody navigates to this node
  GgRouteTreeNode get _nodeToShow {
    if (!hasGivenTree) {
      return child('_INDEX_') ?? this;
    }

    var node = this;
    while (!node.isPage) {
      final next = node.defaultChild ?? node.children.firstOrNull;
      if (next == null) {
        break;
      }
      node = next;
    }
    return node;
  }

  // ...........................................................................
  /// Stages this node and makes sure all regions it lies in are visible
  void _show() {
    for (var owner = root.owner; owner != null; owner = owner.root.owner) {
      if (!owner._isShown) {
        owner._stage();
      }
    }
    _stage();
  }

  // ...........................................................................
  /// Returns true if the node is a part of the staged path of its region.
  /// The root of a region is, as long as the region is open.
  bool get _isShown => isRoot ? isOpen : root.stagedDescendants.contains(this);

  // ################
  // navigate

  // ...........................................................................
  GgRouteTreeNode _startElement(String path) {
    final startElement = path.startsWith('/') ? root : this;
    return startElement;
  }

  // ...........................................................................
  void _navigateTo(String path) {
    path = path.replaceAll('_INDEX_/', '').replaceAll('/_INDEX_', '');

    final pathComponents = path == '/' ? <String>[] : path.split('/');

    // route/_INDEX_ is treated as route/ when navigating
    if (isIndexChild) {
      parent!._navigateTo(path);
    } else {
      _startElement(path).stagedChildPathSegments = pathComponents;
    }
  }

  // ##############
  // Error handling

  Function(GgRouteTreeNodeError)? _errorHandler;

  // ##############
  // JSON handling

  // ...........................................................................
  void _parseJson(Object json, bool parseAllParamsDirectly) {
    if (json is Map) {
      final map = json as Map<String, dynamic>;
      map.forEach((key, value) {
        // ......................................
        // Read children.
        // If the value is a map, create a child.
        if (value is Map) {
          _childToRestore(key)?._parseJson(value, parseAllParamsDirectly);
        } else if (key == isOpenJsonKey) {
          stagedChild?._setIsStaged(false);
          _setIsStaged(true);
        } else if (key == lastChildJsonKey) {
          _restoreLastChild(value as String);
        } else {
          // .................
          // Read staged child
          if (key == stagedChildJsonKey) {
            _childToRestore(value as String)?._setIsStaged(true);
          }

          // ...................
          // Read semantic label
          if (key == semanticLabelJsonKey) {
            semanticLabel = value as String;
          }

          // ...........
          // Read params
          // If an param exists, parse the value into the param
          try {
            if (hasParam(key)) {
              if (value is num || value is bool) {
                param(key)!.value = value;
              } else {
                param(key)!.stringValue = value;
              }
            } else if (parseAllParamsDirectly) {
              if (value is bool) {
                findOrCreateParam<bool>(name: key, seed: value);
              } else if (value is num) {
                findOrCreateParam<num>(name: key, seed: value);
              } else {
                findOrCreateParam<String>(name: key, seed: value);
              }
            } else {
              uriParams[key] = value;
            }
          } catch (e) {
            throw GgRouteTreeNodeError(
              id: 'GRC008477',
              message:
                  'Error while parsing value "$value" for attribute with name "$key" on path "$path": $e',
            );
          }
        }
      });
    } else {
      throw GgRouteTreeNodeError(
        id: 'GRC008476',
        message:
            'Error while reading JSON path "$path". Expected object of type Map, but got ${json.runtimeType}.',
        node: this,
      );
    }
  }

  // ...........................................................................
  /// Restores where the region was closed. A region that is open is not
  /// touched.
  void _restoreLastChild(String name) {
    final last = name == _ownPage ? name : child(name)?.tree.key;
    if (!isOpen && last != null) {
      _writeRouteData(_lastKey, last);
    }
  }

  // ...........................................................................
  /// Returns the child or region a saved state has data for. A given tree may
  /// have changed since then, so null is returned when there is none.
  GgRouteTreeNode? _childToRestore(String name) {
    if (!hasGivenTree) {
      return findOrCreateChild(name);
    }

    final region = _shared.childByName(tree, name, GgRouteRole.region);
    return region == null ? child(name) : _shared.nodeOf(region);
  }

  // ...........................................................................
  /// - [withState] The nodes of a given tree that carry route data or lie
  ///   above such a node. Nothing is to be written for all others.
  Map<dynamic, dynamic> _generateJson(Set<Tree<Json>>? withState) {
    final result = {};

    // Write staged child
    if (stagedChild != null) {
      result[stagedChildJsonKey] = stagedChild!.name;
    } else if (isRegion && isOpen) {
      result[isOpenJsonKey] = true;
    }

    // Write where a region was closed
    final last = isOpen ? null : _RouteTree.read<String>(tree, _lastKey);
    if (last != null) {
      final name = last == _ownPage ? last : _lastChild?.name;
      result.addAll({lastChildJsonKey: ?name});
    }

    // Write semantic labels
    if (_semanticLabel != null) {
      result[semanticLabelJsonKey] = _semanticLabel;
    }

    // Write parameters
    _params.values.forEach((name, value) {
      result[name] = value.jsonDecodedValue;
    });

    // Write children. In a given tree those without any state are left out.
    for (final child in _nodesToSave(withState)) {
      final json = child._generateJson(withState);
      if (json.isNotEmpty || !hasGivenTree) {
        result[child.isRegion ? child.regionName : child.name] = json;
      }
    }
    return result;
  }

  // ...........................................................................
  /// The children and regions a saved state can tell something about. In a
  /// given tree no route node is created for any other node.
  List<GgRouteTreeNode> _nodesToSave(Set<Tree<Json>>? withState) {
    if (withState == null) {
      return [...children];
    }

    final candidates = tree.children.where(withState.contains).toList();
    return [
      for (final role in [GgRouteRole.route, GgRouteRole.region])
        for (final child in candidates)
          if (_shared.roleOf(child) == role) _shared.nodeOf(child),
    ];
  }

  // #########
  // Semantics

  String? get _semanticLabel => _RouteTree.read<String>(tree, 'label');

  // ...........................................................................
}

// #############################################################################
/// Creates an lite route sample node.
GgRouteTreeNode exampleRouteNode({String? name, GgRouteTreeNode? parent}) =>
    GgRouteTreeNode(name: name ?? '_ROOT_', parent: parent);
